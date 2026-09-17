defmodule KiddoWeb.HealthControllerTest do
  use KiddoWeb.ConnCase, async: false

  describe "GET /_ah/livez" do
    test "reports that the application is alive", %{conn: conn} do
      conn = get(conn, "/_ah/livez")

      assert response(conn, 200) == "ok"
      assert get_resp_header(conn, "cache-control") == ["no-store"]
    end
  end

  describe "GET /_ah/readyz" do
    test "reports that the application is ready when the database is available", %{conn: conn} do
      conn = get(conn, "/_ah/readyz")

      assert response(conn, 200) == "ok"
    end
  end

  describe "GET /_ah/healthz" do
    test "reports the overall application health", %{conn: conn} do
      conn = get(conn, "/_ah/healthz")

      assert %{
               "checks" => %{"database" => "ok"},
               "status" => "ok"
             } = json_response(conn, 200)
    end
  end
end
