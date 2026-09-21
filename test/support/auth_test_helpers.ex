defmodule Kiddo.AuthTestHelpers do
  def test_ip_address do
    "test-ip-#{inspect(self())}"
  end

  def id_token(signing_key, issuer, subject, audience, nonce \\ "test-nonce", extra_claims \\ %{}) do
    now = System.system_time(:second)

    claims =
      Map.merge(extra_claims, %{
        "iss" => issuer,
        "sub" => subject,
        "aud" => audience,
        "exp" => now + 300,
        "iat" => now - 1,
        "nonce" => nonce
      })

    signing_key
    |> JOSE.JWT.sign(%{"alg" => "RS256", "kid" => "test-key"}, claims)
    |> JOSE.JWS.compact()
    |> elem(1)
  end
end
