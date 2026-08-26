defmodule KiddoWeb.VerificationController do
  use KiddoWeb, :controller

  alias Kiddo.Accounts.Auth

  def create(conn, params) do
    with {:ok, recipient} <- fetch_param(params, "recipient"),
         {:ok, verification} <- Auth.request_verification(recipient, conn.remote_ip) do
      conn
      |> put_status(:created)
      |> json(%{
        data: %{
          id: verification.id,
          status: Atom.to_string(verification.status),
          expires_at: DateTime.to_iso8601(verification.expires_at)
        }
      })
    else
      {:error, :invalid_request} ->
        json_error(conn, 422, "invalid_request")

      {:error, :invalid_recipient} ->
        json_error(conn, 422, "invalid_request")

      {:error, :rate_limit_exceeded} ->
        json_error(conn, 429, "rate_limit_exceeded")

      {:error, _reason} ->
        json_error(conn, 503, "verification_unavailable")
    end
  end

  defp fetch_param(params, key) do
    case Map.fetch(params, key) do
      {:ok, value} when is_binary(value) and value != "" -> {:ok, value}
      _ -> {:error, :invalid_request}
    end
  end

  defp json_error(conn, status, code) do
    conn
    |> put_status(status)
    |> json(%{error: %{code: code}})
  end
end
