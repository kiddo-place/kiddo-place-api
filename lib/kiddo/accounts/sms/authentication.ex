defmodule Kiddo.Accounts.Sms.Authentication do
  @moduledoc false

  require Ash.Query
  require Logger

  alias AshAuthentication.Errors.AuthenticationFailed
  alias Kiddo.Accounts.{PhoneAccount, User}

  import Ash.Expr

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

  @spec request_code(String.t(), map()) :: :ok | {:error, term()}
  def request_code(phone_number, context \\ %{}) do
    with :ok <- validate_phone_number(phone_number) do
      cond do
        test_number?(phone_number) ->
          :ok

        development?() ->
          code = generate_code()

          :ok =
            Kiddo.Accounts.Sms.CodeStore.put(
              phone_number,
              code,
              verification_lifetime()
            )

          Logger.info("SMS verification code for #{phone_number}: #{code}")
          :ok

        true ->
          request_with_bird(phone_number, context)
      end
    end
  end

  @spec verify_code(String.t(), String.t(), map()) ::
          {:ok, Ash.Resource.record()} | {:error, term()}
  def verify_code(phone_number, code, context \\ %{}) do
    with :ok <- validate_phone_number(phone_number),
         :ok <- validate_code(code),
         :ok <- verify_code_with_provider(phone_number, code, context),
         {:ok, user} <- find_or_create_user(phone_number, context) do
      {:ok, user}
    else
      {:error, :invalid_code} ->
        {:error, authentication_failed()}

      {:error, :verification_not_found} ->
        {:error, authentication_failed()}

      {:error, _reason} = error ->
        error
    end
  end

  defp verify_code_with_provider(phone_number, code, _context) do
    cond do
      test_number?(phone_number) ->
        if Plug.Crypto.secure_compare(test_code(phone_number), code),
          do: :ok,
          else: {:error, :invalid_code}

      development?() ->
        Kiddo.Accounts.Sms.CodeStore.verify(phone_number, code)

      true ->
        Kiddo.Accounts.Sms.Bird.verify_code(phone_number, code)
    end
  end

  defp request_with_bird(phone_number, _context) do
    case Kiddo.Accounts.Sms.Bird.request_code(phone_number) do
      :ok -> :ok
      {:error, _reason} -> {:error, :sms_delivery_failed}
    end
  end

  defp find_or_create_user(phone_number, context) do
    case phone_account(phone_number, context) do
      {:ok, %PhoneAccount{user_id: user_id}} ->
        Ash.get(User, user_id, domain: Kiddo.Accounts, context: ash_context(context))

      {:ok, nil} ->
        with {:ok, user} <-
               Ash.create(User, %{},
                 action: :create_from_sms,
                 domain: Kiddo.Accounts,
                 context: ash_context(context)
               ),
             {:ok, _phone_account} <-
               Ash.create(
                 PhoneAccount,
                 %{
                   phone_number: phone_number,
                   user_id: user.id,
                   verified_at: DateTime.utc_now()
                 },
                 action: :create,
                 domain: Kiddo.Accounts,
                 context: ash_context(context)
               ) do
          {:ok, user}
        end

      {:error, _reason} = error ->
        error
    end
  end

  defp phone_account(phone_number, context) do
    query =
      PhoneAccount
      |> Ash.Query.new()
      |> Ash.Query.filter(expr(phone_number == ^phone_number))

    case Ash.read(query, domain: Kiddo.Accounts, context: ash_context(context)) do
      {:ok, [phone_account]} -> {:ok, phone_account}
      {:ok, []} -> {:ok, nil}
      {:ok, _} -> {:error, :too_many_phone_accounts}
      {:error, reason} -> {:error, reason}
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

  defp ash_context(context) do
    context
    |> Map.new()
    |> Map.update(
      :private,
      %{ash_authentication?: true},
      &Map.put(&1, :ash_authentication?, true)
    )
  end

  defp authentication_failed do
    AuthenticationFailed.exception(
      caused_by: %{module: __MODULE__, message: "SMS verification failed"}
    )
  end
end
