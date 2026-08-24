defmodule Kiddo.Accounts.PhoneAccount do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "phone_accounts"
    repo Kiddo.Repo
  end

  actions do
    defaults [:read]

    create :create do
      accept [:phone_number, :user_id, :verified_at]
      public? false
    end
  end

  policies do
    bypass AshAuthentication.Checks.AshAuthenticationInteraction do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :phone_number, :string do
      allow_nil? false
      public? false
    end

    attribute :verified_at, :utc_datetime_usec do
      allow_nil? false
      public? false
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :user, Kiddo.Accounts.User do
      allow_nil? false
      public? false
    end
  end

  identities do
    identity :unique_phone_number, [:phone_number]
  end
end
