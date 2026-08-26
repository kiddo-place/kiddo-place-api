defmodule Kiddo.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      KiddoWeb.Telemetry,
      Kiddo.Repo,
      {DNSCluster, query: Application.get_env(:kiddo, :dns_cluster_query) || :ignore},
      {Oban,
       AshOban.config(
         Application.fetch_env!(:kiddo, :ash_domains),
         Application.fetch_env!(:kiddo, Oban)
       )},
      {Kiddo.RateLimiter, clean_period: :timer.minutes(1)},
      {Phoenix.PubSub, name: Kiddo.PubSub},
      Kiddo.Accounts.Auth.Verification.CodeStore,
      # Start a worker by calling: Kiddo.Worker.start_link(arg)
      # {Kiddo.Worker, arg},
      # Start to serve requests, typically the last entry
      KiddoWeb.Endpoint,
      {AshAuthentication.Supervisor, [otp_app: :kiddo]}
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Kiddo.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    KiddoWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
