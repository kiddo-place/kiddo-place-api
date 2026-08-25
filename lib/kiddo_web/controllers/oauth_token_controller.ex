defmodule KiddoWeb.OAuthTokenController do
  use KiddoWeb, :controller

  alias AshAuthentication.Jwt
  alias Kiddo.Accounts.{Identity, OIDC, SMS}

  @sms_grant_type "https://api.kiddo.place/auth/grant-type/sms-otp"
  @token_exchange_grant_type "urn:ietf:params:oauth:grant-type:token-exchange"
  @id_token_type "urn:ietf:params:oauth:token-type:id_token"

  def create(conn, %{"grant_type" => @sms_grant_type} = params) do
    with {:ok, phone_number} <- required_param(params, "phone_number"),
         {:ok, code} <- required_param(params, "code"),
         {:ok, user} <- SMS.Authentication.verify_code(phone_number, code),
         {:ok, token, claims} <- Jwt.token_for_user(user, %{"purpose" => "user"}) do
      token_response(conn, token, claims)
    else
      {:error, {:missing_param, param}} ->
        oauth_error(conn, "invalid_request", "Missing required parameter: #{param}.")

      {:error, _reason} ->
        oauth_error(conn, "invalid_grant", "The SMS verification code is invalid or expired.")

      :error ->
        oauth_error(
          conn,
          "server_error",
          "Unable to issue an access token.",
          :internal_server_error
        )
    end
  end

  def create(conn, %{"grant_type" => @token_exchange_grant_type} = params) do
    with {:ok, subject_token_type} <- required_param(params, "subject_token_type"),
         :ok <- validate_subject_token_type(subject_token_type),
         {:ok, subject_token} <- required_param(params, "subject_token"),
         {:ok, nonce} <- required_param(params, "nonce"),
         {:ok, provider, user_info} <- OIDC.verify_id_token(subject_token, nonce),
         {:ok, user} <- Identity.find_or_create_user(provider, user_info),
         {:ok, token, claims} <- Jwt.token_for_user(user, %{"purpose" => "user"}) do
      token_response(conn, token, claims)
    else
      {:error, {:missing_param, param}} ->
        oauth_error(conn, "invalid_request", "Missing required parameter: #{param}.")

      {:error, :unsupported_subject_token_type} ->
        oauth_error(conn, "invalid_request", "The subject token type is not supported.")

      {:error, _reason} ->
        oauth_error(conn, "invalid_grant", "The subject token is invalid or expired.")

      :error ->
        oauth_error(
          conn,
          "server_error",
          "Unable to issue an access token.",
          :internal_server_error
        )
    end
  end

  def create(conn, %{"grant_type" => _grant_type}) do
    oauth_error(conn, "unsupported_grant_type", "The grant type is not supported.")
  end

  def create(conn, _params) do
    oauth_error(conn, "invalid_request", "The grant_type parameter is required.")
  end

  defp token_response(conn, token, claims) do
    conn
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("pragma", "no-cache")
    |> json(%{
      access_token: token,
      token_type: "Bearer",
      expires_in: expires_in(claims)
    })
  end

  defp expires_in(%{"exp" => exp}) when is_integer(exp) do
    max(exp - System.system_time(:second), 0)
  end

  defp expires_in(_claims), do: Jwt.default_lifetime_hrs() * 60 * 60

  defp required_param(params, param) do
    case Map.get(params, param) do
      value when is_binary(value) and value != "" -> {:ok, value}
      _ -> {:error, {:missing_param, param}}
    end
  end

  defp validate_subject_token_type(@id_token_type), do: :ok

  defp validate_subject_token_type(_subject_token_type),
    do: {:error, :unsupported_subject_token_type}

  defp oauth_error(conn, error, description, status \\ :bad_request) do
    conn
    |> put_status(status)
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("pragma", "no-cache")
    |> json(%{error: error, error_description: description})
  end
end
