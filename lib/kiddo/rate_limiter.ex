defmodule Kiddo.RateLimiter do
  use Hammer, backend: :ets

  @spec verification_key(term(), map()) :: String.t()
  def verification_key(_changeset, context) do
    ip_address = Map.get(context, :ip_address, "unknown")

    digest = digest("verification-ip:" <> canonical_ip(ip_address))

    "verification:ip:" <> Base.encode16(digest, case: :lower)
  end

  @spec friend_code_validation_key(term(), map()) :: String.t()
  def friend_code_validation_key(_subject, context),
    do: actor_key("friend-code-validation", context)

  @spec profile_creation_key(term(), map()) :: String.t()
  def profile_creation_key(_subject, context), do: actor_key("profile-creation", context)

  defp actor_key(namespace, context) do
    actor_id =
      case Map.get(context, :actor) do
        %{id: id} when is_binary(id) -> id
        _ -> "unknown"
      end

    digest = digest(namespace <> "-actor:" <> actor_id)
    namespace <> ":actor:" <> Base.encode16(digest, case: :lower)
  end

  defp digest(value) do
    :crypto.mac(
      :hmac,
      :sha256,
      Application.fetch_env!(:kiddo, :access_token_signing_secret),
      value
    )
  end

  defp canonical_ip(ip_address) when is_tuple(ip_address) do
    ip_address
    |> :inet.ntoa()
    |> IO.iodata_to_binary()
  end

  defp canonical_ip(ip_address) when is_binary(ip_address), do: ip_address
  defp canonical_ip(_ip_address), do: "unknown"
end
