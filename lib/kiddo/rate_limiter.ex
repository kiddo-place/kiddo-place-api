defmodule Kiddo.RateLimiter do
  use Hammer, backend: :ets

  @spec verification_key(term(), map()) :: String.t()
  def verification_key(_changeset, context) do
    ip_address = Map.get(context, :ip_address, "unknown")

    digest =
      :crypto.mac(
        :hmac,
        :sha256,
        Application.fetch_env!(:kiddo, :access_token_signing_secret),
        "verification-ip:" <> canonical_ip(ip_address)
      )

    "verification:ip:" <> Base.encode16(digest, case: :lower)
  end

  defp canonical_ip(ip_address) when is_tuple(ip_address) do
    ip_address
    |> :inet.ntoa()
    |> IO.iodata_to_binary()
  end

  defp canonical_ip(ip_address) when is_binary(ip_address), do: ip_address
  defp canonical_ip(_ip_address), do: "unknown"
end
