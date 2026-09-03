defmodule KiddoWeb.Plugs.OpsBasicAuthTest do
  use ExUnit.Case, async: false

  import Plug.Conn
  import Plug.Test

  alias KiddoWeb.Plugs.OpsBasicAuth

  @password "test-ops-origin-password"

  setup do
    previous_enabled = Application.get_env(:kiddo, :ops_origin_auth_enabled)
    previous_password = Application.get_env(:kiddo, :ops_origin_password)
    Application.put_env(:kiddo, :ops_origin_auth_enabled, true)
    Application.put_env(:kiddo, :ops_origin_password, @password)

    on_exit(fn ->
      Application.put_env(:kiddo, :ops_origin_auth_enabled, previous_enabled)
      Application.put_env(:kiddo, :ops_origin_password, previous_password)
    end)

    :ok
  end

  test "allows a request with the configured password" do
    conn =
      conn(:get, "/ops/admin")
      |> put_req_header("authorization", Plug.BasicAuth.encode_basic_auth("operator", @password))
      |> OpsBasicAuth.call([])

    refute conn.halted
    assert conn.status == nil
  end

  test "bypasses authentication when disabled" do
    Application.put_env(:kiddo, :ops_origin_auth_enabled, false)

    conn = OpsBasicAuth.call(conn(:get, "/ops/admin"), [])

    refute conn.halted
    assert conn.status == nil
  end

  test "allows any username when the origin password is correct" do
    conn =
      conn(:get, "/ops/admin")
      |> put_req_header(
        "authorization",
        Plug.BasicAuth.encode_basic_auth("admin@example.com", @password)
      )
      |> OpsBasicAuth.call([])

    refute conn.halted
  end

  test "rejects a missing credential" do
    conn = OpsBasicAuth.call(conn(:get, "/ops/admin"), [])

    assert conn.halted
    assert conn.status == 401
    assert get_resp_header(conn, "www-authenticate") == ["Basic realm=\"ops\""]
    assert conn.resp_body == "Unauthorized"
  end

  test "rejects an incorrect password" do
    conn =
      conn(:get, "/ops/admin")
      |> put_req_header(
        "authorization",
        Plug.BasicAuth.encode_basic_auth("operator", "wrong-password")
      )
      |> OpsBasicAuth.call([])

    assert conn.halted
    assert conn.status == 401
  end

  test "fails closed when the origin password is empty" do
    Application.put_env(:kiddo, :ops_origin_password, "")

    assert_raise ArgumentError, "missing or empty :ops_origin_password configuration", fn ->
      OpsBasicAuth.call(conn(:get, "/ops/admin"), [])
    end
  end
end
