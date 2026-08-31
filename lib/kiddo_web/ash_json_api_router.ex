defmodule KiddoWeb.AshJsonApiRouter do
  use AshJsonApi.Router,
    domains: [Kiddo.Accounts, Kiddo.Places, Kiddo.Social, Kiddo.Notifications],
    open_api: "/open_api"
end
