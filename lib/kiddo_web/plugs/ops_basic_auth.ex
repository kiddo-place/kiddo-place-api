defmodule KiddoWeb.Plugs.OpsBasicAuth do
  @moduledoc """
  Verifies a shared origin password injected by the authentication proxy.

  The username is intentionally ignored because the proxy (like oauth2-proxy)
  usually uses the authenticated user's identity as the Basic Auth username.
  """

  import Plug.Conn

  @realm "ops"

  def init(opts), do: opts

  def call(conn, _opts) do
    case Application.fetch_env!(:kiddo, :ops_origin_auth_enabled) do
      false -> conn
      true -> authenticate(conn)
    end
  end

  defp authenticate(conn) do
    expected_password =
      case Application.fetch_env(:kiddo, :ops_origin_password) do
        {:ok, password} when is_binary(password) and byte_size(password) > 0 -> password
        _ -> raise ArgumentError, "missing or empty :ops_origin_password configuration"
      end

    case Plug.BasicAuth.parse_basic_auth(conn) do
      {_username, password} when is_binary(password) ->
        if Plug.Crypto.secure_compare(expected_password, password) do
          conn
        else
          unauthorized(conn)
        end

      :error ->
        unauthorized(conn)
    end
  end

  defp unauthorized(conn) do
    conn
    |> Plug.BasicAuth.request_basic_auth(realm: @realm)
    |> halt()
  end
end
