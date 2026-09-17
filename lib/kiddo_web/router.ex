defmodule KiddoWeb.Router do
  use KiddoWeb, :router

  import Oban.Web.Router
  import AshAuthentication.Plug.Helpers
  import AshAdmin.Router
  import Phoenix.LiveDashboard.Router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {KiddoWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]

    plug :load_from_bearer
    plug :set_actor, :user
    plug KiddoWeb.Plugs.Locale
  end

  pipeline :ops do
    plug KiddoWeb.Plugs.OpsBasicAuth
  end

  scope "/_ah", KiddoWeb do
    get "/livez", HealthController, :livez
    get "/readyz", HealthController, :readyz
    get "/healthz", HealthController, :healthz
  end

  scope "/v1" do
    pipe_through [:api]

    if Application.compile_env(:kiddo, :dev_routes, false) do
      forward "/swaggerui", OpenApiSpex.Plug.SwaggerUI,
        path: "/v1/open_api",
        default_model_expand_depth: 4
    end

    forward "/", KiddoWeb.AshJsonApiRouter
  end

  scope "/auth", KiddoWeb do
    pipe_through [:api]

    post "/verifications", VerificationController, :create
    post "/token", OAuthTokenController, :create
    post "/revoke", OAuthTokenController, :revoke
  end

  # Other scopes may use custom stacks.
  # scope "/api", KiddoWeb do
  #   pipe_through :api
  # end

  # Enable Swoosh mailbox preview in development
  if Application.compile_env(:kiddo, :dev_routes) do
    scope "/dev" do
      pipe_through :browser

      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  scope "/ops" do
    pipe_through [:ops, :browser]
    # defense-in-depth for admin auth:
    # - /ops/* has basic auth
    # - on prod, the entire phoenix app should be behind a proxy service
    # - on prod, the entire phoenix app should NOT be exposed to the public internet
    # - there should be an auth proxy (like oauth2-proxy) that's publicly exposed to the internet
    # - the auth proxy proxies all api-requests to the phoenix app
    # - all other routes require authentication in the auth proxy
    # - the auth proxy forwards a basic auth header for /ops/* routes
    # - this basic auth just exists in case the elixir app is accidentally public to the internet
    # Result:
    # - /ops/* has auth at the proxy layer
    # - /ops/* is not publicly available
    # - /ops/* doesn't show a basic auth prompt - only when it's accessed without the proxy

    live_dashboard "/runtime", metrics: KiddoWeb.Telemetry
    oban_dashboard("/oban")
    ash_admin "/admin"
  end

  defp load_from_bearer(conn, opts) do
    AshAuthentication.Plug.Helpers.retrieve_from_bearer(conn, :kiddo, opts)
  end
end
