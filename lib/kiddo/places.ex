defmodule Kiddo.Places do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    error_handler {Kiddo.JsonApiErrorHandler, :handle_error, []}

    routes do
      base_route "/places", Kiddo.Places.Place do
        index :nearby, paginate?: false
      end
    end
  end

  resources do
    resource Kiddo.Places.Place
    resource Kiddo.Places.DataSource
  end
end
