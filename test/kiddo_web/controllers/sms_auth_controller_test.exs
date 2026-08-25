defmodule KiddoWeb.SmsAuthControllerTest do
  use KiddoWeb.ConnCase, async: false

  @phone_number "+491234567890"

  test "requests a code through the JSON API", %{conn: conn} do
    conn = json_post(conn, "/auth/sms/request_code", %{phone_number: @phone_number})

    assert %{"data" => %{"status" => "code_sent"}} = json_response(conn, 200)
  end

  test "rejects a non-E.164 phone number", %{conn: conn} do
    conn = json_post(conn, "/auth/sms/request_code", %{phone_number: "4155552671"})

    assert %{"error" => %{"code" => "invalid_request"}} = json_response(conn, 422)
  end

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end
end
