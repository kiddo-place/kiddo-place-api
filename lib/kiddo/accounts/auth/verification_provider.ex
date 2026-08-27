defmodule Kiddo.Accounts.Auth.VerificationProvider do
  alias Kiddo.Accounts.Auth.Verification

  @spec valid_recipient?(term()) :: boolean()
  def valid_recipient?(recipient) when is_binary(recipient) do
    Regex.match?(~r/\A\+[1-9][0-9]{1,14}\z/, recipient)
  end

  def valid_recipient?(_), do: false

  @spec valid_code?(term()) :: boolean()
  def valid_code?(code) when is_binary(code), do: Regex.match?(~r/\A[0-9]{6}\z/, code)
  def valid_code?(_), do: false

  @spec test_recipient?(String.t()) :: boolean()
  def test_recipient?(recipient), do: Map.has_key?(test_recipients(), recipient)

  @spec test_code(String.t()) :: String.t() | nil
  def test_code(recipient), do: Map.get(test_recipients(), recipient)

  @spec development?() :: boolean()
  def development?,
    do: Application.get_env(:kiddo, :verification_mode, :development) != :production

  @spec request(Verification.t()) :: {:ok, map()} | {:error, term()}
  def request(%Verification{type: :sms_bird} = verification) do
    with {:ok, provider_reference} <- Verification.Bird.request_code(verification) do
      {:ok, %{"provider_reference" => provider_reference}}
    end
  end

  def request(%Verification{type: :sms_mock} = verification) do
    with {:ok, code} <- Verification.Mock.request_code(verification) do
      {:ok, %{"code" => code}}
    end
  end

  def request(%Verification{type: :sms_test} = verification),
    do: Verification.Test.request_code(verification)

  @spec verify(Verification.t(), String.t()) :: :ok | {:error, term()}
  def verify(%Verification{} = verification, code) do
    if valid_code?(code) do
      verify_with_provider(verification, code)
    else
      {:error, :invalid_code}
    end
  end

  defp verify_with_provider(%Verification{type: :sms_bird} = verification, code),
    do: Verification.Bird.verify_code(verification, code)

  defp verify_with_provider(%Verification{type: :sms_mock} = verification, code),
    do: Verification.Mock.verify_code(verification, code)

  defp verify_with_provider(%Verification{type: :sms_test} = verification, code),
    do: Verification.Test.verify_code(verification, code)

  defp test_recipients do
    Application.get_env(:kiddo, :verification_test_recipients, %{})
  end
end
