defmodule Kiddo.Accounts.Profile do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  postgres do
    table "profiles"
    repo Kiddo.Repo
  end

  json_api do
    type "profile"
  end

  actions do
    defaults [:read]

    create :create do
      primary? true
      accept [:display_name, :locale, :kids]
      change relate_actor(:user)
    end

    update :update do
      accept [:display_name, :locale, :kids]
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if relates_to_actor_via(:user)
    end

    policy action_type(:create) do
      authorize_if relating_to_actor(:user)
    end

    policy action_type(:update) do
      authorize_if relates_to_actor_via(:user)
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :display_name, :string do
      allow_nil? false
      public? true
    end

    attribute :locale, :string do
      allow_nil? false
      public? true
    end

    attribute :kids, {:array, :string} do
      allow_nil? false
      public? true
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
    identity :unique_user, [:user_id]
  end
end
