defmodule KiddoWeb.OAuthTokenControllerTest do
  use KiddoWeb.ConnCase, async: false

  require Ash.Query

  import Kiddo.AuthTestHelpers, only: [test_ip_address: 0]
  import Ash.Expr

  alias Kiddo.Accounts.Auth.{AccessToken, RefreshToken}
  alias Kiddo.Accounts.Auth

  @recipient "+491234567890"
  @otp_verification_grant_type "https://api.kiddo.place/auth/grant-type/otp-verification"
  @token_exchange_grant_type "urn:ietf:params:oauth:grant-type:token-exchange"
  @refresh_token_grant_type "refresh_token"
  @id_token_type "urn:ietf:params:oauth:token-type:id_token"

  setup do
    old_auth_providers = Application.get_env(:kiddo, :auth_providers)
    old_http_adapter = Application.get_env(:kiddo, :auth_http_adapter)
    signing_key = JOSE.JWK.generate_key({:rsa, 2048})
    public_key = JOSE.JWK.to_public(signing_key) |> JOSE.JWK.to_map() |> elem(1)

    Application.put_env(:kiddo, :auth_providers,
      google: [client_id: "google-client-id"],
      apple: [client_id: "place.kiddo.app"]
    )

    Application.put_env(
      :kiddo,
      :auth_http_adapter,
      {Assent.HTTPAdapter.Req, [plug: {Req.Test, __MODULE__}]}
    )

    Req.Test.stub(__MODULE__, fn conn ->
      Req.Test.json(conn, %{"keys" => [Map.put(public_key, "kid", "test-key")]})
    end)

    on_exit(fn ->
      Application.put_env(:kiddo, :auth_providers, old_auth_providers)
      Application.put_env(:kiddo, :auth_http_adapter, old_http_adapter)
    end)

    {:ok, signing_key: signing_key}
  end

  describe "OTP verification grant" do
    test "exchanges a verification code for an OAuth bearer access token", %{conn: _conn} do
      {:ok, verification} = Auth.request_verification(@recipient, test_ip_address())

      conn =
        form_post(build_conn(), "/auth/token", %{
          grant_type: @otp_verification_grant_type,
          verification_id: verification.id,
          code: "123456"
        })

      assert %{
               "access_token" => access_token,
               "expires_in" => expires_in,
               "refresh_token" => refresh_token,
               "refresh_token_expires_in" => refresh_token_expires_in,
               "token_type" => "Bearer"
             } = json_response(conn, 200)

      assert is_binary(access_token)
      assert is_integer(expires_in)
      assert expires_in in 3590..3600
      assert is_binary(refresh_token)
      assert refresh_token_expires_in in 31_535_000..31_536_000

      assert {:ok, [stored_refresh_token]} = find_refresh_token(refresh_token)
      assert stored_refresh_token.token_hash == :crypto.hash(:sha256, refresh_token)
      refute stored_refresh_token.token_hash == refresh_token
    end

    test "rejects an invalid verification grant", %{conn: conn} do
      {:ok, verification} = Auth.request_verification(@recipient, test_ip_address())

      conn =
        form_post(conn, "/auth/token", %{
          grant_type: @otp_verification_grant_type,
          verification_id: verification.id,
          code: "000000"
        })

      assert %{"error" => "invalid_grant"} = json_response(conn, 400)
    end
  end

  describe "refresh_token grant" do
    test "rotates a refresh token and revokes its family when it is reused", %{conn: conn} do
      %{"access_token" => original_access_token, "refresh_token" => refresh_token} =
        issue_token_pair(conn)

      conn =
        form_post(build_conn(), "/auth/token", %{
          grant_type: @refresh_token_grant_type,
          refresh_token: refresh_token
        })

      assert %{"access_token" => access_token, "refresh_token" => replacement} =
               json_response(conn, 200)

      assert replacement != refresh_token
      assert is_binary(access_token)
      refute access_token_revoked?(original_access_token)
      refute access_token_revoked?(access_token)

      assert {:ok, [consumed_token]} = find_refresh_token(refresh_token)
      assert %DateTime{} = consumed_token.consumed_at
      assert is_nil(consumed_token.revoked_at)

      conn =
        form_post(build_conn(), "/auth/token", %{
          grant_type: @refresh_token_grant_type,
          refresh_token: refresh_token
        })

      assert %{"error" => "invalid_grant"} = json_response(conn, 400)

      assert {:ok, [consumed_token]} = find_refresh_token(refresh_token)
      assert %DateTime{} = consumed_token.revoked_at
      assert {:ok, [replacement_token]} = find_refresh_token(replacement)
      assert %DateTime{} = replacement_token.revoked_at
      assert access_token_revoked?(original_access_token)
      assert access_token_revoked?(access_token)
    end
  end

  describe "token revocation endpoint" do
    test "revokes refresh tokens through the RFC 7009 endpoint", %{conn: conn} do
      %{"access_token" => access_token, "refresh_token" => refresh_token} =
        issue_token_pair(conn)

      %{"access_token" => other_access_token} = issue_token_pair(build_conn())

      conn =
        form_post(build_conn(), "/auth/revoke", %{
          token: refresh_token,
          token_type_hint: "refresh_token"
        })

      assert response(conn, 200) == ""
      assert get_resp_header(conn, "cache-control") == ["no-store"]
      assert access_token_revoked?(access_token)
      refute access_token_revoked?(other_access_token)

      conn =
        form_post(build_conn(), "/auth/token", %{
          grant_type: @refresh_token_grant_type,
          refresh_token: refresh_token
        })

      assert %{"error" => "invalid_grant"} = json_response(conn, 400)
    end

    test "revokes access tokens through the RFC 7009 endpoint", %{conn: conn} do
      %{"access_token" => access_token} = issue_token_pair(conn)

      conn =
        form_post(conn, "/auth/revoke", %{
          token: access_token,
          token_type_hint: "access_token"
        })

      assert response(conn, 200) == ""

      assert AshAuthentication.TokenResource.token_revoked?(AccessToken, access_token,
               domain: Kiddo.Accounts,
               context: %{private: %{ash_authentication?: true}}
             )
    end

    test "requires a token for revocation", %{conn: conn} do
      conn = form_post(conn, "/auth/revoke", %{})

      assert %{"error" => "invalid_request"} = json_response(conn, 400)
    end
  end

  describe "token exchange grant" do
    test "exchanges a Google ID token and creates a local identity", %{
      conn: conn,
      signing_key: signing_key
    } do
      subject_token =
        id_token(signing_key, "https://accounts.google.com", "google-user", "google-client-id")

      conn =
        form_post(conn, "/auth/token", %{
          grant_type: @token_exchange_grant_type,
          subject_token_type: @id_token_type,
          subject_token: subject_token,
          nonce: "test-nonce"
        })

      assert %{"access_token" => access_token, "token_type" => "Bearer"} =
               json_response(conn, 200)

      assert is_binary(access_token)
    end

    test "exchanges an Apple ID token", %{conn: conn, signing_key: signing_key} do
      subject_token =
        id_token(signing_key, "https://appleid.apple.com", "apple-user", "place.kiddo.app")

      conn =
        form_post(conn, "/auth/token", %{
          grant_type: @token_exchange_grant_type,
          subject_token_type: @id_token_type,
          subject_token: subject_token,
          nonce: "test-nonce"
        })

      assert %{"access_token" => access_token, "token_type" => "Bearer"} =
               json_response(conn, 200)

      assert is_binary(access_token)
    end

    test "requires the ID token nonce", %{conn: conn, signing_key: signing_key} do
      subject_token =
        id_token(signing_key, "https://accounts.google.com", "google-user", "google-client-id")

      conn =
        form_post(conn, "/auth/token", %{
          grant_type: @token_exchange_grant_type,
          subject_token_type: @id_token_type,
          subject_token: subject_token
        })

      assert %{"error" => "invalid_request"} = json_response(conn, 400)
    end
  end

  defp form_post(conn, path, params) do
    conn
    |> put_req_header("content-type", "application/x-www-form-urlencoded")
    |> post(path, URI.encode_query(params))
  end

  defp issue_token_pair(conn) do
    {:ok, verification} = Auth.request_verification(@recipient, test_ip_address())

    conn =
      form_post(conn, "/auth/token", %{
        grant_type: @otp_verification_grant_type,
        verification_id: verification.id,
        code: "123456"
      })

    json_response(conn, 200)
  end

  defp find_refresh_token(refresh_token) do
    token_hash = :crypto.hash(:sha256, refresh_token)

    query =
      RefreshToken
      |> Ash.Query.new()
      |> Ash.Query.filter(expr(token_hash == ^token_hash))

    Ash.read(query,
      domain: Kiddo.Accounts,
      context: %{private: %{kiddo_refresh_tokens?: true}}
    )
  end

  defp access_token_revoked?(access_token) do
    AshAuthentication.TokenResource.token_revoked?(AccessToken, access_token,
      domain: Kiddo.Accounts,
      context: %{private: %{ash_authentication?: true}}
    )
  end

  defp id_token(signing_key, issuer, subject, audience) do
    now = System.system_time(:second)

    claims = %{
      "iss" => issuer,
      "sub" => subject,
      "aud" => audience,
      "exp" => now + 300,
      "iat" => now - 1,
      "nonce" => "test-nonce"
    }

    signing_key
    |> JOSE.JWT.sign(%{"alg" => "RS256", "kid" => "test-key"}, claims)
    |> JOSE.JWS.compact()
    |> elem(1)
  end
end
