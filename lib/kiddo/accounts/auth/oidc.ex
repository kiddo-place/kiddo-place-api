defmodule Kiddo.Accounts.Auth.OIDC do
  @moduledoc """
  Validates OIDC ID tokens from supported providers.
  """

  @google_issuers ["https://accounts.google.com", "accounts.google.com"]
  @apple_issuer "https://appleid.apple.com"
  @mock_issuer "http://localhost:8187/default"

  @spec verify_id_token(String.t(), String.t()) ::
          {:ok, atom(), map()} | {:error, :invalid_subject_token}
  def verify_id_token(subject_token, nonce) do
    with {:ok, %{"iss" => issuer}} <- Joken.peek_claims(subject_token),
         {:ok, provider} <- provider_for_issuer(issuer),
         {:ok} <- provider_enabled?(provider),
         {:ok, jwt} <-
           Assent.Strategy.OIDC.validate_id_token(
             provider_config(provider, issuer, nonce),
             subject_token
           ) do
      {:ok, provider, jwt.claims}
    else
      _ -> {:error, :invalid_subject_token}
    end
  end

  defp provider_for_issuer(issuer) when issuer in @google_issuers, do: {:ok, :google}
  defp provider_for_issuer(@apple_issuer), do: {:ok, :apple}
  defp provider_for_issuer(@mock_issuer), do: {:ok, :mock_e2e}

  defp provider_for_issuer(_), do: {:error, :unsupported_issuer}

  defp provider_enabled?(provider) do
    client_id =
      Application.get_env(:kiddo, :auth_providers, [])
      |> Keyword.get(provider, [])
      |> Keyword.get(:client_id, nil)

    if is_binary(client_id) and String.trim(client_id) do
      {:ok}
    else
      {:error, :provider_disabled}
    end
  end

  defp provider_config(:google, issuer, nonce) do
    oidc_config(
      :google,
      nonce,
      issuer,
      "https://www.googleapis.com/oauth2/v3/certs"
    )
  end

  defp provider_config(:apple, issuer, nonce) do
    oidc_config(
      :apple,
      nonce,
      issuer,
      "https://appleid.apple.com/auth/keys"
    )
  end

  defp provider_config(:mock_e2e, issuer, nonce) do
    oidc_config(
      :mock_e2e,
      nonce,
      issuer,
      "http://localhost:8187/default/jwks"
    )
  end

  defp oidc_config(provider, nonce, issuer, jwks_uri) do
    provider_config =
      Application.get_env(:kiddo, :auth_providers, []) |> Keyword.get(provider, [])

    [
      client_id: Keyword.get(provider_config, :client_id),
      openid_configuration: %{"issuer" => issuer, "jwks_uri" => jwks_uri},
      session_params: %{nonce: nonce},
      id_token_signed_response_alg: "RS256"
    ]
    |> maybe_put_google_jwt_adapter(provider, provider_config)
    |> maybe_put_http_adapter()
  end

  defp maybe_put_google_jwt_adapter(config, :google, provider_config) do
    client_id = Keyword.fetch!(provider_config, :client_id)
    authorized_parties = [client_id | Keyword.get(provider_config, :authorized_parties, [])]

    Keyword.put(config, :jwt_adapter, {
      Kiddo.Accounts.Auth.GoogleJWTAdapter,
      [audience: client_id, authorized_parties: Enum.uniq(authorized_parties)]
    })
  end

  defp maybe_put_google_jwt_adapter(config, _provider, _provider_config), do: config

  defp maybe_put_http_adapter(config) do
    case Application.get_env(:kiddo, :auth_http_adapter) do
      nil -> config
      adapter -> Keyword.put(config, :http_adapter, adapter)
    end
  end
end
