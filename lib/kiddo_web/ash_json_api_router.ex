defmodule KiddoWeb.AshJsonApiRouter do
  use AshJsonApi.Router,
    domains: [Kiddo.Accounts, Kiddo.Places, Kiddo.Social],
    open_api: "/open_api"
end
