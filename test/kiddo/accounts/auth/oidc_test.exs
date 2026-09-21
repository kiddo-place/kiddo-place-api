defmodule Kiddo.Accounts.Auth.OIDCTest do
  use Kiddo.DataCase, async: false

  import Kiddo.AuthTestHelpers

  alias Kiddo.Accounts.Auth.OIDC

  setup do
    old_auth_providers = Application.get_env(:kiddo, :auth_providers)
    old_http_adapter = Application.get_env(:kiddo, :auth_http_adapter)
    signing_key = JOSE.JWK.generate_key({:rsa, 2048})
    public_key = JOSE.JWK.to_public(signing_key) |> JOSE.JWK.to_map() |> elem(1)

    Application.put_env(:kiddo, :auth_providers,
      google: [
        client_id: "google-client-id",
        authorized_parties: ["android-client-id"]
      ]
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

  test "verifies a supported OIDC ID token", %{signing_key: signing_key} do
    token =
      id_token(signing_key, "https://accounts.google.com", "google-user", "google-client-id")

    assert {:ok, :google, %{"sub" => "google-user"}} = OIDC.verify_id_token(token, "test-nonce")
  end

  test "verifies a Google Android ID token", %{signing_key: signing_key} do
    token =
      id_token(
        signing_key,
        "https://accounts.google.com",
        "google-user",
        "google-client-id",
        "test-nonce",
        %{"azp" => "android-client-id"}
      )

    assert {:ok, :google, %{"sub" => "google-user"}} = OIDC.verify_id_token(token, "test-nonce")
  end

  test "rejects an untrusted Google authorized party", %{signing_key: signing_key} do
    token =
      id_token(
        signing_key,
        "https://accounts.google.com",
        "google-user",
        "google-client-id",
        "test-nonce",
        %{"azp" => "untrusted-client-id"}
      )

    assert {:error, :invalid_subject_token} = OIDC.verify_id_token(token, "test-nonce")
  end

  test "rejects an unsupported issuer", %{signing_key: signing_key} do
    token = id_token(signing_key, "https://accounts.example.com", "user", "client")

    assert {:error, :invalid_subject_token} = OIDC.verify_id_token(token, "test-nonce")
  end

  test "rejects a malformed ID token" do
    assert {:error, :invalid_subject_token} = OIDC.verify_id_token("not-a-jwt", "test-nonce")
  end
end
