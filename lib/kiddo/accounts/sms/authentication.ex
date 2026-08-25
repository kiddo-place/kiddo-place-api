defmodule Kiddo.Accounts.SMS.Authentication do
  @moduledoc """
  Service to verify phone numbers via SMS.

  Uses `Kiddo.Accounts.SMS.Bird` under the hood as API client.
  """

  require Logger

  alias Kiddo.Accounts.Identity

  @verification_lifetime_seconds 600

  @spec valid_phone_number?(term()) :: boolean()
  def valid_phone_number?(phone_number) when is_binary(phone_number) do
    Regex.match?(~r/\A\+[1-9][0-9]{1,14}\z/, phone_number)
  end

  def valid_phone_number?(_), do: false

  @spec valid_code?(term()) :: boolean()
  def valid_code?(code) when is_binary(code), do: Regex.match?(~r/\A[0-9]{6}\z/, code)
  def valid_code?(_), do: false

  @spec test_number?(String.t()) :: boolean()
  def test_number?(phone_number), do: Map.has_key?(test_numbers(), phone_number)

  @spec test_code(String.t()) :: String.t() | nil
  def test_code(phone_number), do: Map.get(test_numbers(), phone_number)

  @spec development?() :: boolean()
  def development?, do: Application.get_env(:kiddo, :sms_mode, :development) != :production

  @spec request_code(String.t()) :: :ok | {:error, term()}
  def request_code(phone_number) do
    with :ok <- validate_phone_number(phone_number) do
      cond do
        test_number?(phone_number) ->
          :ok

        development?() ->
          code = generate_code()

          :ok =
            Kiddo.Accounts.SMS.CodeStore.put(
              phone_number,
              code,
              verification_lifetime()
            )

          Logger.info("SMS verification code for #{phone_number}: #{code}")
          :ok

        true ->
          request_with_bird(phone_number)
      end
    end
  end

  @spec verify_code(String.t(), String.t()) ::
          {:ok, Ash.Resource.record()} | {:error, term()}
  def verify_code(phone_number, code) do
    with :ok <- validate_phone_number(phone_number),
         :ok <- validate_code(code),
         :ok <- verify_code_with_provider(phone_number, code),
         {:ok, user} <- Identity.find_or_create_user(:sms, %{"sub" => phone_number}) do
      {:ok, user}
    end
  end

  defp verify_code_with_provider(phone_number, code) do
    cond do
      test_number?(phone_number) ->
        if Plug.Crypto.secure_compare(test_code(phone_number), code),
          do: :ok,
          else: {:error, :invalid_code}

      development?() ->
        Kiddo.Accounts.SMS.CodeStore.verify(phone_number, code)

      true ->
        Kiddo.Accounts.SMS.Bird.verify_code(phone_number, code)
    end
  end

  defp request_with_bird(phone_number) do
    case Kiddo.Accounts.SMS.Bird.request_code(phone_number) do
      :ok -> :ok
      {:error, _reason} -> {:error, :sms_delivery_failed}
    end
  end

  defp validate_phone_number(phone_number) do
    if valid_phone_number?(phone_number), do: :ok, else: {:error, :invalid_phone_number}
  end

  defp validate_code(code) do
    if valid_code?(code), do: :ok, else: {:error, :invalid_code}
  end

  defp test_numbers do
    Application.get_env(:kiddo, :sms_test_numbers, %{})
  end

  defp verification_lifetime do
    Application.get_env(
      :kiddo,
      :sms_verification_lifetime_seconds,
      @verification_lifetime_seconds
    )
  end

  defp generate_code do
    :crypto.strong_rand_bytes(4)
    |> :binary.decode_unsigned()
    |> rem(1_000_000)
    |> Integer.to_string()
    |> String.pad_leading(6, "0")
  end
end
