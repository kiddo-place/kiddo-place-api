defmodule KiddoWeb.AshJsonApiRouter do
  use AshJsonApi.Router,
    domains: [Kiddo.Accounts, Kiddo.Places, Kiddo.Social, Kiddo.Notifications, Kiddo.Apps],
    open_api: "/open_api",
    before_dispatch: {__MODULE__, :before_dispatch, []}

  def before_dispatch(conn, _route_info) do
    KiddoWeb.Plugs.Locale.call(conn, [])
  end
end
