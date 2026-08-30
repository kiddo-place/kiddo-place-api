defmodule Kiddo.Accounts.Auth.RefreshToken do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "refresh_tokens"
    repo Kiddo.Repo

    custom_indexes do
      index [:session_id]
      index [:user_id]
      index [:expires_at]
    end

    references do
      reference :session, on_delete: :delete
      reference :user, on_delete: :delete
    end
  end

  actions do
    read :read do
      primary? true
      public? false
    end

    read :get_by_token_hash do
      get? true
      public? false
      argument :token_hash, :binary, allow_nil?: false, sensitive?: true
      filter expr(token_hash == ^arg(:token_hash))
    end

    read :get_by_token do
      get? true
      public? false
      argument :token, :string, allow_nil?: false, sensitive?: true
      prepare Kiddo.Accounts.Auth.Preparations.GetByToken
    end

    create :create do
      accept [:token_hash, :user_id, :session_id, :expires_at]
      public? false
    end

    update :consume do
      accept []
      public? false
      require_atomic? true

      argument :token_hash, :binary do
        allow_nil? false
        sensitive? true
      end

      change filter(
               expr(
                 token_hash == ^arg(:token_hash) and
                   is_nil(consumed_at) and
                   is_nil(revoked_at) and
                   expires_at > now()
               )
             )

      change atomic_update(:consumed_at, expr(now()))
    end

    update :revoke do
      accept []
      public? false
      require_atomic? true

      change filter(expr(is_nil(revoked_at)))
      change atomic_update(:revoked_at, expr(now()))
    end

    destroy :expunge_expired do
      public? false
      change filter(expr(expires_at < now()))
    end
  end

  policies do
    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :token_hash, :binary do
      allow_nil? false
      public? false
      sensitive? true
    end

    attribute :session_id, :uuid do
      allow_nil? false
      public? false
    end

    attribute :expires_at, :utc_datetime_usec do
      allow_nil? false
      public? false
    end

    attribute :consumed_at, :utc_datetime_usec do
      public? false
    end

    attribute :revoked_at, :utc_datetime_usec do
      public? false
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :session, Kiddo.Accounts.Auth.Session do
      define_attribute? false
      allow_nil? false
    end

    belongs_to :user, Kiddo.Accounts.User do
      allow_nil? false
    end
  end

  identities do
    identity :unique_token_hash, [:token_hash]
  end
end
