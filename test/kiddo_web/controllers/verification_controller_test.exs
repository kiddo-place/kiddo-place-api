defmodule KiddoWeb.VerificationControllerTest do
  use KiddoWeb.ConnCase, async: false

  @recipient "+491234567890"

  test "creates a verification through the JSON API", %{conn: conn} do
    conn = json_post(conn, "/auth/verifications", %{recipient: @recipient})

    assert %{
             "data" => %{
               "id" => id,
               "status" => "pending",
               "expires_at" => expires_at
             }
           } = json_response(conn, 201)

    assert {:ok, _} = Ecto.UUID.cast(id)
    assert {:ok, _datetime, 0} = DateTime.from_iso8601(expires_at)
  end

  test "rejects a non-E.164 recipient", %{conn: conn} do
    conn = json_post(conn, "/auth/verifications", %{recipient: "4155552671"})

    assert %{"error" => %{"code" => "invalid_request"}} = json_response(conn, 422)
  end

  defp json_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(body))
  end
end
