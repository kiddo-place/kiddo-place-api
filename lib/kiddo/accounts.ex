defmodule Kiddo.Accounts do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    routes do
      base_route "/profiles", Kiddo.Accounts.Profile do
        get :read
        post :create
      end
    end
  end

  resources do
    resource Kiddo.Accounts.Token
    resource Kiddo.Accounts.RefreshToken
    resource Kiddo.Accounts.User
    resource Kiddo.Accounts.ApiKey
    resource Kiddo.Accounts.Profile
    resource Kiddo.Accounts.UserIdentity
  end
end
