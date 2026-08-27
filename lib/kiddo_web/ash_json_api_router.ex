defmodule KiddoWeb.AshJsonApiRouter do
  use AshJsonApi.Router,
    domains: [Kiddo.Accounts, Kiddo.Places],
    open_api: "/open_api"
end
