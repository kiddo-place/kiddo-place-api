defmodule Kiddo.Accounts.AuthTest do
  use Kiddo.DataCase, async: false

  import Kiddo.AuthTestHelpers

  alias Kiddo.Accounts.Auth

  @id_token_type "urn:ietf:params:oauth:token-type:id_token"
  @recipient "+491234567890"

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

  test "exchanges a verified code for an access and refresh token pair" do
    assert {:ok, verification} = Auth.request_verification(@recipient, test_ip_address())
    assert {:ok, token_pair} = Auth.exchange_verification_code(verification.id, "123456")

    assert_access_and_refresh_tokens(token_pair)
  end

  test "returns the provider error when the code is invalid" do
    assert {:ok, verification} = Auth.request_verification(@recipient, test_ip_address())
    assert {:error, :invalid_code} = Auth.exchange_verification_code(verification.id, "000000")
  end

  test "rejects unsupported subject token types" do
    assert {:error, :unsupported_subject_token_type} =
             Auth.exchange_oidc_token("urn:unsupported", "subject-token", "nonce")
  end

  test "exchanges a verified OIDC ID token for an access and refresh token pair", %{
    signing_key: signing_key
  } do
    subject_token =
      id_token(signing_key, "https://accounts.google.com", "google-user", "google-client-id")

    assert {:ok, token_pair} =
             Auth.exchange_oidc_token(@id_token_type, subject_token, "test-nonce")

    assert_access_and_refresh_tokens(token_pair)
  end

  test "rotates and revokes refresh tokens" do
    assert {:ok, verification} = Auth.request_verification(@recipient, test_ip_address())
    assert {:ok, original} = Auth.exchange_verification_code(verification.id, "123456")
    assert {:ok, replacement} = Auth.rotate_refresh_token(original.refresh_token)
    assert replacement.refresh_token != original.refresh_token

    assert :ok = Auth.revoke_token(replacement.refresh_token, "refresh_token")
    assert {:error, :invalid_grant} = Auth.rotate_refresh_token(replacement.refresh_token)
  end

  test "revokes access tokens through the authentication boundary" do
    assert {:ok, verification} = Auth.request_verification(@recipient, test_ip_address())

    assert {:ok, %{access_token: access_token}} =
             Auth.exchange_verification_code(verification.id, "123456")

    assert :ok = Auth.revoke_token(access_token, "access_token")
  end

  defp assert_access_and_refresh_tokens(%{
         access_token: access_token,
         access_claims: access_claims,
         refresh_token: refresh_token,
         refresh_token_expires_at: refresh_token_expires_at
       }) do
    assert is_binary(access_token)
    assert is_map(access_claims)
    assert is_binary(refresh_token)
    assert %DateTime{} = refresh_token_expires_at
  end
end
