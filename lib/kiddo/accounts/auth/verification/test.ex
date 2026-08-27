defmodule Kiddo.Accounts.Auth.Verification.Test do
  alias Kiddo.Accounts.Auth.{Verification, VerificationProvider}

  @spec request_code(Verification.t()) :: {:ok, map()}
  def request_code(_verification), do: {:ok, %{}}

  @spec verify_code(Verification.t(), String.t()) :: :ok | {:error, :invalid_code}
  def verify_code(%Verification{recipient: recipient}, code) do
    case VerificationProvider.test_code(recipient) do
      expected_code when is_binary(expected_code) ->
        if Plug.Crypto.secure_compare(expected_code, code), do: :ok, else: {:error, :invalid_code}

      _ ->
        {:error, :invalid_code}
    end
  end
end
