defmodule KiddoWeb.SmsAuthControllerTest do
  use KiddoWeb.ConnCase, async: false

  @phone_number "+491234567890"

  test "requests a code through the JSON API", %{conn: conn} do
    conn = json_post(conn, "/api/auth/sms/request_code", %{phone_number: @phone_number})

    assert %{"data" => %{"status" => "code_sent"}} = json_response(conn, 200)
  end

  test "verifies a code and returns a bearer token", %{conn: conn} do
    conn = json_post(conn, "/api/auth/sms/request_code", %{phone_number: @phone_number})
    assert json_response(conn, 200)

    conn =
      json_post(build_conn(), "/api/auth/sms/verify_code", %{
        phone_number: @phone_number,
        code: "123456"
      })

    assert %{"authentication" => %{"status" => "success", "bearer" => token}} =
             json_response(conn, 200)

    assert is_binary(token)
  end

  test "rejects a non-E.164 phone number", %{conn: conn} do
    conn = json_post(conn, "/api/auth/sms/request_code", %{phone_number: "4155552671"})

    assert %{"error" => %{"code" => "invalid_request"}} = json_response(conn, 422)
  end

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end
end
