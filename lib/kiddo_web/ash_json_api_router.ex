defmodule KiddoWeb.AshJsonApiRouter do
  use AshJsonApi.Router,
    domains: [Kiddo.Accounts],
    open_api: "/open_api"
end
