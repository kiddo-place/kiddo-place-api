defmodule Kiddo.Social do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    routes do
      base_route "/activities", Kiddo.Social.Activity do
        post :create
      end

      base_route "/activity_events", Kiddo.Social.ActivityEvent do
        post :create
      end
    end
  end

  resources do
    resource Kiddo.Social.Activity
    resource Kiddo.Social.ActivityEvent
  end
end
