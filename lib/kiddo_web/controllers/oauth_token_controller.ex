defmodule KiddoWeb.OAuthTokenController do
  use KiddoWeb, :controller

  alias AshAuthentication.Jwt
  alias Kiddo.Accounts.Auth

  @otp_verification_grant_type "https://api.kiddo.place/auth/grant-type/otp-verification"
  @token_exchange_grant_type "urn:ietf:params:oauth:grant-type:token-exchange"
  @refresh_token_grant_type "refresh_token"

  def create(conn, %{"grant_type" => @otp_verification_grant_type} = params) do
    with {:ok, verification_id} <- required_param(params, "verification_id"),
         {:ok, code} <- required_param(params, "code"),
         {:ok, token_pair} <- Auth.exchange_verification_code(verification_id, code) do
      token_response(conn, token_pair)
    else
      {:error, {:missing_param, param}} ->
        oauth_error(
          conn,
          "invalid_request",
          dgettext("errors", "Missing required parameter: %{param}.", param: param)
        )

      {:error, _reason} ->
        oauth_error(
          conn,
          "invalid_grant",
          dgettext(
            "errors",
            "The verification code is invalid, expired, or no longer usable."
          )
        )

      :error ->
        oauth_error(
          conn,
          "server_error",
          dgettext("errors", "Unable to issue an access token."),
          :internal_server_error
        )
    end
  end

  def create(conn, %{"grant_type" => @token_exchange_grant_type} = params) do
    with {:ok, subject_token_type} <- required_param(params, "subject_token_type"),
         {:ok, subject_token} <- required_param(params, "subject_token"),
         {:ok, nonce} <- required_param(params, "nonce"),
         {:ok, token_pair} <- Auth.exchange_oidc_token(subject_token_type, subject_token, nonce) do
      token_response(conn, token_pair)
    else
      {:error, {:missing_param, param}} ->
        oauth_error(
          conn,
          "invalid_request",
          dgettext("errors", "Missing required parameter: %{param}.", param: param)
        )

      {:error, :unsupported_subject_token_type} ->
        oauth_error(
          conn,
          "invalid_request",
          dgettext("errors", "The subject token type is not supported.")
        )

      {:error, _reason} ->
        oauth_error(
          conn,
          "invalid_grant",
          dgettext("errors", "The subject token is invalid or expired.")
        )

      :error ->
        oauth_error(
          conn,
          "server_error",
          dgettext("errors", "Unable to issue an access token."),
          :internal_server_error
        )
    end
  end

  def create(conn, %{"grant_type" => @refresh_token_grant_type} = params) do
    with {:ok, refresh_token} <- required_param(params, "refresh_token"),
         {:ok, token_pair} <- Auth.rotate_refresh_token(refresh_token) do
      token_response(conn, token_pair)
    else
      {:error, {:missing_param, param}} ->
        oauth_error(
          conn,
          "invalid_request",
          dgettext("errors", "Missing required parameter: %{param}.", param: param)
        )

      {:error, _reason} ->
        oauth_error(
          conn,
          "invalid_grant",
          dgettext("errors", "The refresh token is invalid or has been revoked.")
        )
    end
  end

  def create(conn, %{"grant_type" => _grant_type}) do
    oauth_error(
      conn,
      "unsupported_grant_type",
      dgettext("errors", "The grant type is not supported.")
    )
  end

  def create(conn, _params) do
    oauth_error(
      conn,
      "invalid_request",
      dgettext("errors", "The grant_type parameter is required.")
    )
  end

  def revoke(conn, params) do
    with {:ok, token} <- required_param(params, "token") do
      Auth.revoke_token(token, Map.get(params, "token_type_hint"))

      conn
      |> put_resp_header("cache-control", "no-store")
      |> put_resp_header("pragma", "no-cache")
      # empty body is intentional! https://www.rfc-editor.org/info/rfc7009/#section-2.2
      |> send_resp(200, "")
    else
      {:error, {:missing_param, param}} ->
        oauth_error(
          conn,
          "invalid_request",
          dgettext("errors", "Missing required parameter: %{param}.", param: param)
        )
    end
  end

  defp token_response(conn, %{
         access_token: access_token,
         access_claims: access_claims,
         refresh_token: refresh_token,
         refresh_token_expires_at: refresh_token_expires_at
       }) do
    conn
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("pragma", "no-cache")
    |> json(%{
      access_token: access_token,
      token_type: "Bearer",
      expires_in: expires_in(access_claims),
      refresh_token: refresh_token,
      refresh_token_expires_in: expires_in(refresh_token_expires_at)
    })
  end

  defp expires_in(%{"exp" => exp}) when is_integer(exp) do
    max(exp - System.system_time(:second), 0)
  end

  defp expires_in(%DateTime{} = expires_at) do
    max(DateTime.diff(expires_at, DateTime.utc_now()), 0)
  end

  defp expires_in(_claims), do: Jwt.default_lifetime_hrs() * 60 * 60

  defp required_param(params, param) do
    case Map.get(params, param) do
      value when is_binary(value) and value != "" -> {:ok, value}
      _ -> {:error, {:missing_param, param}}
    end
  end

  defp oauth_error(conn, error, description, status \\ :bad_request) do
    conn
    |> put_status(status)
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("pragma", "no-cache")
    |> json(%{error: error, error_description: description})
  end
end
