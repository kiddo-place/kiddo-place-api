defmodule Kiddo.Accounts.Auth.Verification.Mock do
  @moduledoc """
  Generates verification codes locally without relying on an SMS provider.
  """

  require Logger

  alias Kiddo.Accounts.Auth.Verification

  @spec request_code(Verification.t()) :: {:ok, String.t()}
  def request_code(%Verification{recipient: recipient}) do
    code = generate_code()
    Logger.info("Verification code for #{recipient}: #{code}")
    {:ok, code}
  end

  @spec verify_code(Verification.t(), String.t()) :: :ok | {:error, :invalid_code}
  def verify_code(%Verification{metadata: metadata}, code) do
    case Map.get(metadata || %{}, "code") do
      expected_code when is_binary(expected_code) ->
        if Plug.Crypto.secure_compare(expected_code, code), do: :ok, else: {:error, :invalid_code}

      _ ->
        {:error, :invalid_code}
    end
  end

  defp generate_code do
    :crypto.strong_rand_bytes(4)
    |> :binary.decode_unsigned()
    |> rem(1_000_000)
    |> Integer.to_string()
    |> String.pad_leading(6, "0")
  end
end
