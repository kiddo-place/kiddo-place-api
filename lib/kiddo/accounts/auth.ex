defmodule Kiddo.Accounts.Auth do
  @moduledoc """
  Coordinates account authentication flows and access-token and refresh-token operations.

  Provider modules verify external credentials, while this module resolves the
  authenticated identity and issues the application's access and refresh token pair.
  """

  alias AshAuthentication.TokenResource.Actions
  alias Kiddo.Accounts.Auth.{AccessToken, OIDC, Session, Verification, VerificationProvider}

  @id_token_type "urn:ietf:params:oauth:token-type:id_token"
  @verification_lifetime_seconds 600
  @max_verification_attempts 10
  @authentication_context %{private: %{ash_authentication?: true}}

  @spec request_verification(String.t(), tuple() | String.t()) ::
          {:ok, Verification.t()} | {:error, term()}
  def request_verification(recipient, ip_address) do
    with :ok <- validate_recipient(recipient),
         type <- verification_type(recipient),
         expires_at <- DateTime.add(DateTime.utc_now(), verification_lifetime(), :second),
         {:ok, verification} <- create_verification(type, recipient, expires_at, ip_address),
         {:ok, verification} <- request_and_store_provider_reference(verification) do
      {:ok, verification}
    else
      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec exchange_verification_code(String.t(), String.t()) ::
          {:ok, Session.session_result()} | {:error, term()}
  def exchange_verification_code(verification_id, code) do
    with {:ok, verification} <- get_verification(verification_id) do
      case verify_pending_verification(verification, code) do
        :ok ->
          complete_verification(verification)

        {:error, :invalid_code} = error ->
          record_failed_attempt(verification)
          error

        {:error, :expired} = error ->
          _ = Kiddo.Accounts.mark_verification_expired(verification)
          error

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @spec exchange_oidc_token(String.t(), String.t(), String.t()) ::
          {:ok, Session.session_result()} | {:error, term()}
  def exchange_oidc_token(subject_token_type, subject_token, nonce) do
    with :ok <- validate_subject_token_type(subject_token_type),
         {:ok, provider, user_info} <- OIDC.verify_id_token(subject_token, nonce),
         {:ok, user} <- Kiddo.Accounts.find_or_create_user_from_identity(provider, user_info),
         {:ok, token_pair} <- Kiddo.Accounts.issue_session_for_user(user.id) do
      {:ok, token_pair}
    end
  end

  @spec rotate_refresh_token(String.t()) ::
          {:ok, Session.session_result()} | {:error, term()}
  def rotate_refresh_token(refresh_token) do
    case Kiddo.Accounts.rotate_session(refresh_token) do
      {:ok, %{error: reason}} -> {:error, reason}
      {:error, error} -> {:error, normalize_rotation_error(error)}
      result -> result
    end
  end

  @spec revoke_token(String.t(), String.t() | nil) :: :ok
  def revoke_token(token, "refresh_token") do
    case Kiddo.Accounts.find_refresh_token_by_token(token) do
      {:ok, refresh_token} when not is_nil(refresh_token) ->
        revoke_session_and_ignore_result(refresh_token.session_id)

      {:ok, nil} ->
        revoke_access_token_and_ignore_result(token)

      {:error, _reason} ->
        :ok
    end
  end

  def revoke_token(token, _hint) do
    case revoke_access_token(token) do
      :ok -> :ok
      :error -> revoke_refresh_token_and_ignore_result(token)
    end
  end

  defp revoke_access_token(access_token) do
    case Actions.revoke(AccessToken, access_token,
           domain: Kiddo.Accounts,
           context: @authentication_context
         ) do
      :ok -> :ok
      {:error, _reason} -> :error
    end
  end

  defp revoke_access_token_and_ignore_result(access_token) do
    _ = revoke_access_token(access_token)
    :ok
  end

  defp revoke_session_and_ignore_result(session_id) do
    case Kiddo.Accounts.get_session_by_id(session_id) do
      {:ok, %{status: :revoked}} ->
        :ok

      {:ok, session} ->
        _ = Kiddo.Accounts.revoke_session(session)
        :ok

      {:error, _reason} ->
        :ok
    end
  end

  defp revoke_refresh_token_and_ignore_result(token) do
    case Kiddo.Accounts.find_refresh_token_by_token(token) do
      {:ok, refresh_token} when not is_nil(refresh_token) ->
        revoke_session_and_ignore_result(refresh_token.session_id)

      _ ->
        :ok
    end

    :ok
  end

  defp normalize_rotation_error(error) do
    description = Ash.Error.error_descriptions(error)

    cond do
      String.contains?(description, ":reuse_detected") -> :reuse_detected
      String.contains?(description, ":invalid_grant") -> :invalid_grant
      true -> error
    end
  end

  defp validate_subject_token_type(@id_token_type), do: :ok

  defp validate_subject_token_type(_subject_token_type),
    do: {:error, :unsupported_subject_token_type}

  defp validate_recipient(recipient) do
    if VerificationProvider.valid_recipient?(recipient),
      do: :ok,
      else: {:error, :invalid_recipient}
  end

  defp verification_type(recipient) do
    cond do
      VerificationProvider.test_recipient?(recipient) -> :sms_test
      VerificationProvider.development?() -> :sms_code_store
      true -> :sms_bird
    end
  end

  defp verification_lifetime do
    Application.get_env(
      :kiddo,
      :verification_lifetime_seconds,
      @verification_lifetime_seconds
    )
  end

  defp store_provider_reference(verification, nil), do: {:ok, verification}

  defp store_provider_reference(verification, provider_reference) do
    Kiddo.Accounts.set_verification_provider_reference(verification, provider_reference)
  end

  defp create_verification(type, recipient, expires_at, ip_address) do
    case Kiddo.Accounts.create_verification(type, recipient, expires_at,
           context: Map.put(@authentication_context, :ip_address, ip_address)
         ) do
      {:ok, verification} ->
        {:ok, verification}

      {:error, error} ->
        {:error, normalize_verification_error(error)}
    end
  end

  defp normalize_verification_error(%AshRateLimiter.LimitExceeded{}),
    do: :rate_limit_exceeded

  defp normalize_verification_error(%{errors: errors} = error) when is_list(errors) do
    if Enum.any?(errors, &rate_limit_error?/1),
      do: :rate_limit_exceeded,
      else: error
  end

  defp normalize_verification_error(error), do: error

  defp rate_limit_error?(%AshRateLimiter.LimitExceeded{}), do: true

  defp rate_limit_error?(%{errors: errors}) when is_list(errors),
    do: Enum.any?(errors, &rate_limit_error?/1)

  defp rate_limit_error?(_error), do: false

  defp request_and_store_provider_reference(verification) do
    case VerificationProvider.request(verification) do
      {:ok, provider_reference} ->
        case store_provider_reference(verification, provider_reference) do
          {:ok, verification} ->
            {:ok, verification}

          {:error, reason} ->
            _ = Kiddo.Accounts.destroy_verification(verification)
            {:error, reason}
        end

      {:error, reason} ->
        _ = Kiddo.Accounts.destroy_verification(verification)
        {:error, reason}
    end
  end

  defp get_verification(verification_id) do
    case Kiddo.Accounts.get_verification_by_id(verification_id) do
      {:ok, nil} -> {:error, :invalid_code}
      result -> result
    end
  end

  defp verify_pending_verification(%Verification{status: :pending} = verification, code) do
    if DateTime.compare(DateTime.utc_now(), verification.expires_at) != :lt do
      {:error, :expired}
    else
      VerificationProvider.verify(verification, code)
    end
  end

  defp verify_pending_verification(_verification, _code), do: {:error, :invalid_code}

  defp complete_verification(verification) do
    with {:ok, _verification} <- Kiddo.Accounts.mark_verification_verified(verification),
         {:ok, user} <-
           Kiddo.Accounts.find_or_create_user_from_identity(
             "sms",
             %{"sub" => verification.recipient}
           ),
         {:ok, token_pair} <- Kiddo.Accounts.issue_session_for_user(user.id) do
      {:ok, token_pair}
    end
  end

  defp record_failed_attempt(verification) do
    case Kiddo.Accounts.record_verification_failed_attempt(verification) do
      {:ok, updated_verification}
      when updated_verification.attempts >= @max_verification_attempts ->
        _ = Kiddo.Accounts.mark_verification_failed(updated_verification)
        :ok

      _ ->
        :ok
    end
  end
end
