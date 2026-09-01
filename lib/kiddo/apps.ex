defmodule Kiddo.Apps do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    routes do
      base_route "/remote_config", Kiddo.Apps.RemoteConfig do
        index :read
        get :read, route: "/:key"
      end
    end
  end

  resources do
    resource Kiddo.Apps.RemoteConfig
  end
end
