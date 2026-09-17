defmodule KiddoWeb.HealthController do
  use KiddoWeb, :controller

  @database_timeout 1_000

  def livez(conn, _params) do
    probe_response(conn, :ok, "ok")
  end

  def readyz(conn, _params) do
    case database_status() do
      :ok -> probe_response(conn, :ok, "ok")
      :error -> probe_response(conn, :service_unavailable, "not ready")
    end
  end

  def healthz(conn, _params) do
    database_status = database_status()
    status = if database_status == :ok, do: :ok, else: :service_unavailable

    conn
    |> put_status(status)
    |> put_resp_header("cache-control", "no-store")
    |> json(%{
      status: if(status == :ok, do: "ok", else: "unhealthy"),
      checks: %{database: if(database_status == :ok, do: "ok", else: "unhealthy")}
    })
  end

  defp database_status do
    case Kiddo.Repo.query("SELECT 1", [], timeout: @database_timeout, log: false) do
      {:ok, _result} -> :ok
      {:error, _reason} -> :error
    end
  rescue
    _error -> :error
  end

  defp probe_response(conn, status, body) do
    conn
    |> put_status(status)
    |> put_resp_header("cache-control", "no-store")
    |> text(body)
  end
end
