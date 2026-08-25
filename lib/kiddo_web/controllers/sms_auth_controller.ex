defmodule KiddoWeb.SmsAuthController do
  use KiddoWeb, :controller

  alias Kiddo.Accounts.SMS

  def request_code(conn, params) do
    with {:ok, phone_number} <- fetch_param(params, "phone_number"),
         :ok <- validate_phone_number(phone_number),
         :ok <- SMS.Authentication.request_code(phone_number) do
      json(conn, %{data: %{status: "code_sent"}})
    else
      {:error, reason} -> render_error(conn, reason)
    end
  end

  defp fetch_param(params, key) do
    case Map.fetch(params, key) do
      {:ok, value} when is_binary(value) and value != "" -> {:ok, value}
      _ -> {:error, :invalid_request}
    end
  end

  defp validate_phone_number(phone_number) do
    if SMS.Authentication.valid_phone_number?(phone_number),
      do: :ok,
      else: {:error, :invalid_request}
  end

  defp render_error(conn, :invalid_request),
    do: json_error(conn, 422, "invalid_request")

  defp render_error(conn, _reason),
    do: authentication_error(conn)

  defp authentication_error(conn) do
    conn
    |> put_status(401)
    |> json(%{authentication: %{status: :failed}})
  end

  defp json_error(conn, status, code) do
    conn
    |> put_status(status)
    |> json(%{error: %{code: code}})
  end
end
