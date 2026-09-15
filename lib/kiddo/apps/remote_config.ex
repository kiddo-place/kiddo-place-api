defmodule Kiddo.Apps.RemoteConfig do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Apps,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  postgres do
    table "remote_config"
    repo Kiddo.Repo
  end

  json_api do
    type "remote_config"

    primary_key do
      keys :key
    end
  end

  actions do
    defaults [:read]

    update :update do
      public? false
      primary? true
      accept [:key, :value, :description]
    end

    create :create do
      public? false
      primary? true
      accept [:key, :value, :description]
    end

    destroy :destroy do
      public? false
      primary? true
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if always()
    end

    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :key, :string do
      allow_nil? false
      public? true
    end

    attribute :value, :map do
      allow_nil? false
      public? true
    end

    attribute :description, :string do
      allow_nil? true
      public? false
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end

  identities do
    identity :unique_key, [:key]
  end
end
