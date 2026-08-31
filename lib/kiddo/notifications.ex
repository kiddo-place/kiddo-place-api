defmodule Kiddo.Notifications do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    routes do
      base_route "/push_registrations", Kiddo.Notifications.PushRegistration do
        post :create
      end
    end
  end

  resources do
    resource Kiddo.Notifications.PushRegistration
  end
end
