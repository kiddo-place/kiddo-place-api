defmodule KiddoWeb.OAuthTokenControllerTest do
  use KiddoWeb.ConnCase, async: false

  @phone_number "+491234567890"
  @sms_grant_type "https://api.kiddo.place/auth/grant-type/sms-otp"
  @token_exchange_grant_type "urn:ietf:params:oauth:grant-type:token-exchange"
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

  test "exchanges an SMS code for an OAuth bearer token", %{conn: conn} do
    conn =
      form_post(conn, "/auth/token", %{
        grant_type: @sms_grant_type,
        phone_number: @phone_number,
        code: "123456"
      })

    assert %{
             "access_token" => token,
             "expires_in" => expires_in,
             "token_type" => "Bearer"
           } = json_response(conn, 200)

    assert is_binary(token)
    assert is_integer(expires_in)
  end

  test "rejects an invalid SMS grant", %{conn: conn} do
    conn =
      form_post(conn, "/auth/token", %{
        grant_type: @sms_grant_type,
        phone_number: @phone_number,
        code: "000000"
      })

    assert %{"error" => "invalid_grant"} = json_response(conn, 400)
  end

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

    assert %{"access_token" => token, "token_type" => "Bearer"} = json_response(conn, 200)
    assert is_binary(token)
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

    assert %{"access_token" => token, "token_type" => "Bearer"} = json_response(conn, 200)
    assert is_binary(token)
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

  defp form_post(conn, path, params) do
    conn
    |> put_req_header("content-type", "application/x-www-form-urlencoded")
    |> post(path, URI.encode_query(params))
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
