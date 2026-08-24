defmodule Kiddo.Accounts do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain]

  admin do
    show? true
  end

  resources do
    resource Kiddo.Accounts.Token
    resource Kiddo.Accounts.User
    resource Kiddo.Accounts.ApiKey
  end
end
