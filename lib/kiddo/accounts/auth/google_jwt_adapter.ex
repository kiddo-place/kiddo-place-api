defmodule Kiddo.Accounts.Auth.GoogleJWTAdapter do
  @moduledoc """
  Adapts Google's Android ID token claims for Assent's OIDC validation.

  Google Android ID tokens use the Web Client ID as `aud` and the Android
  Client ID as `azp`. Assent currently requires those values to be identical.
  """

  @behaviour Assent.JWTAdapter

  @impl true
  def sign(claims, alg, secret, opts) do
    Assent.JWTAdapter.JOSE.sign(claims, alg, secret, opts)
  end

  @impl true
  def verify(token, secret, opts) do
    with {:ok, jwt} <- Assent.JWTAdapter.JOSE.verify(token, secret, opts),
         {:ok, jwt} <- normalize_authorized_party(jwt, opts) do
      {:ok, jwt}
    end
  end

  defp normalize_authorized_party(
         %{claims: %{"azp" => azp} = claims} = jwt,
         opts
       ) do
    authorized_parties = Keyword.get(opts, :authorized_parties, [])
    audience = Keyword.fetch!(opts, :audience)

    if azp in authorized_parties do
      {:ok, %{jwt | claims: Map.put(claims, "azp", audience)}}
    else
      {:error, "Invalid authorized party #{inspect(azp)} in ID Token"}
    end
  end

  defp normalize_authorized_party(jwt, _opts), do: {:ok, jwt}
end
