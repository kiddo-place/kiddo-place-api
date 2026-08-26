defmodule Kiddo.Accounts.Auth do
  @moduledoc """
  Coordinates account authentication flows and access-token and refresh-token operations.

  Provider modules verify external credentials, while this module resolves the
  authenticated identity and issues the application's access and refresh token pair.
  """

  alias AshAuthentication.TokenResource.Actions
  alias Kiddo.Accounts.Auth.{AccessToken, OIDC, SMS, Session}

  @id_token_type "urn:ietf:params:oauth:token-type:id_token"
  @authentication_context %{private: %{ash_authentication?: true}}

  @spec exchange_sms_code(String.t(), String.t()) ::
          {:ok, Session.session_result()} | {:error, term()}
  def exchange_sms_code(phone_number, code) do
    with :ok <- SMS.verify_code(phone_number, code),
         {:ok, user} <-
           Kiddo.Accounts.find_or_create_user_from_identity("sms", %{"sub" => phone_number}),
         {:ok, token_pair} <- Kiddo.Accounts.issue_session_for_user(user.id) do
      {:ok, token_pair}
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
end
