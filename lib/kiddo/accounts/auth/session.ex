defmodule Kiddo.Accounts.Auth.Session do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  alias Kiddo.Accounts.Auth.{AccessToken, RefreshToken}

  @type session_result :: %{
          access_token: String.t(),
          refresh_token: String.t(),
          access_claims: map(),
          refresh_token_expires_at: DateTime.t()
        }

  postgres do
    table "sessions"
    repo Kiddo.Repo

    custom_indexes do
      index [:user_id]
      index [:status]
    end

    references do
      reference :user, on_delete: :delete
    end
  end

  actions do
    read :read do
      primary? true
      public? false
    end

    read :get_by_id do
      get? true
      public? false
      argument :id, :uuid, allow_nil?: false
      filter expr(id == ^arg(:id))
    end

    create :create do
      accept [:user_id]
      public? false
    end

    action :issue_for_user, :map do
      description "Creates a session and issues an access and refresh token."
      argument :user_id, :uuid, allow_nil?: false
      public? false
      transaction? true
      touches_resources [Kiddo.Accounts.User, RefreshToken, AccessToken]
      run Kiddo.Accounts.Auth.Reactors.CreateSessionAndTokens
    end

    action :rotate, :map do
      description "Rotates a refresh token within its session."
      argument :refresh_token, :string, allow_nil?: false, sensitive?: true
      public? false
      transaction? true
      touches_resources [Kiddo.Accounts.User, RefreshToken, AccessToken]
      run Kiddo.Accounts.Auth.Reactors.RotateSession
    end

    update :revoke do
      accept []
      public? false
      require_atomic? true
      touches_resources [RefreshToken, AccessToken]

      change filter(expr(status == :active))
      change set_attribute(:status, :revoked)
      change atomic_update(:revoked_at, expr(now()))
      change cascade_update(:refresh_tokens, action: :revoke)
      change cascade_update(:access_tokens, action: :revoke)
    end
  end

  policies do
    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :user_id, :uuid do
      allow_nil? false
      public? false
    end

    attribute :status, :atom do
      allow_nil? false
      public? false
      default :active
      constraints one_of: [:active, :revoked]
    end

    attribute :revoked_at, :utc_datetime_usec do
      public? false
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :user, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? false
    end

    has_many :refresh_tokens, RefreshToken do
      destination_attribute :session_id
    end

    has_many :access_tokens, AccessToken do
      destination_attribute :session_id
    end
  end
end
