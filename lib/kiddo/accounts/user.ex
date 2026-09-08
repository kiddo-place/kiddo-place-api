defmodule Kiddo.Accounts.User do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshAuthentication, AshJsonApi.Resource]

  authentication do
    add_ons do
      log_out_everywhere do
        apply_on_password_change? true
      end
    end

    tokens do
      enabled? true
      token_resource Kiddo.Accounts.Auth.AccessToken
      token_lifetime 1
      signing_secret Kiddo.Secrets
      store_all_tokens? true
      require_token_presence_for_authentication? true
    end

    strategies do
      api_key :api_key do
        api_key_relationship :valid_api_keys
        api_key_hash_attribute :api_key_hash
      end
    end
  end

  postgres do
    table "users"
    repo Kiddo.Repo
  end

  json_api do
    type "user"
    always_include_linkage [:profile, :friend_code]
    includes [:profile, :friend_code]
  end

  actions do
    defaults [:read]

    read :me do
      get? true
      prepare build(load: [:profile, :friend_code])
    end

    update :update do
      accept [:locale]
      public? true
    end

    destroy :destroy do
      public? true
    end

    create :create do
      accept []
      public? false
    end

    create :create_from_identity do
      accept []
      public? false
    end

    read :get_by_id do
      get? true
      public? false
      argument :id, :uuid, allow_nil?: false
      filter expr(id == ^arg(:id))
    end

    action :find_or_create_from_identity, :struct do
      constraints instance_of: __MODULE__
      argument :provider, :string, allow_nil?: false
      argument :user_info, :map, allow_nil?: false
      public? false
      transaction? true
      run Kiddo.Accounts.Auth.Reactors.FindOrCreateUserFromIdentity
    end

    read :get_by_subject do
      description "Get a user by the subject claim in a JWT"
      argument :subject, :string, allow_nil?: false
      get? true
      prepare AshAuthentication.Preparations.FilterBySubject
    end

    read :sign_in_with_api_key do
      argument :api_key, :string, allow_nil?: false
      prepare AshAuthentication.Strategy.ApiKey.SignInPreparation
    end
  end

  policies do
    bypass AshAuthentication.Checks.AshAuthenticationInteraction do
      authorize_if always()
    end

    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy [action(:me), actor_present()] do
      authorize_if expr(id == ^actor(:id))
    end

    policy [action_type(:update), actor_present()] do
      authorize_if expr(id == ^actor(:id))
    end

    policy [action(:destroy), actor_present()] do
      authorize_if expr(id == ^actor(:id))
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :locale, :string do
      allow_nil? true
      public? true
    end
  end

  relationships do
    has_many :valid_api_keys, Kiddo.Accounts.Auth.ApiKey do
      filter expr(valid)
    end

    has_one :profile, Kiddo.Accounts.Profile do
      allow_nil? true
      public? true
    end

    has_one :friend_code, Kiddo.Social.FriendCode do
      allow_nil? true
      destination_attribute :owner_id
      public? true
    end

    many_to_many :friends, __MODULE__ do
      through Kiddo.Social.FriendshipEdge
      source_attribute_on_join_resource :user_id
      destination_attribute_on_join_resource :friend_id
      public? false
    end

    has_many :refresh_tokens, Kiddo.Accounts.Auth.RefreshToken

    has_many :sessions, Kiddo.Accounts.Auth.Session

    has_many :push_registrations, Kiddo.Notifications.PushRegistration
  end
end
