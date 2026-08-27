defmodule Kiddo.Accounts.Auth.Verification do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshRateLimiter]

  postgres do
    table "verifications"
    repo Kiddo.Repo

    custom_indexes do
      index [:status]
      index [:expires_at]
    end
  end

  rate_limit do
    backend Kiddo.RateLimiter

    action :create,
      limit: 10,
      per: :timer.minutes(10),
      key: &Kiddo.RateLimiter.verification_key/2,
      on: :before_transaction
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
      primary? true
      public? false
      accept [:type, :recipient, :expires_at]
    end

    update :set_metadata do
      public? false
      require_atomic? true
      accept [:metadata]
      change filter(expr(status == :pending))
    end

    update :mark_verified do
      public? false
      require_atomic? true
      accept []

      change filter(expr(status == :pending and expires_at > now()))
      change set_attribute(:status, :verified)
      change atomic_update(:verified_at, expr(now()))
    end

    update :record_failed_attempt do
      public? false
      require_atomic? true
      accept []

      change filter(expr(status == :pending and expires_at > now() and attempts < 10))
      change atomic_update(:attempts, expr(attempts + 1))
    end

    update :mark_failed do
      public? false
      require_atomic? true
      accept []

      change filter(expr(status == :pending and attempts >= 10))
      change set_attribute(:status, :failed)
    end

    update :mark_expired do
      public? false
      require_atomic? true
      accept []

      change filter(expr(status == :pending and expires_at <= now()))
      change set_attribute(:status, :expired)
    end

    destroy :destroy do
      public? false
    end
  end

  policies do
    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :type, :atom do
      allow_nil? false
      public? false
      constraints one_of: [:sms_bird, :sms_mock, :sms_test]
    end

    attribute :recipient, :string do
      allow_nil? false
      public? false
      sensitive? true
    end

    attribute :status, :atom do
      allow_nil? false
      public? false
      default :pending
      constraints one_of: [:pending, :verified, :failed, :expired]
    end

    attribute :attempts, :integer do
      allow_nil? false
      public? false
      default 0
    end

    attribute :expires_at, :utc_datetime_usec do
      allow_nil? false
      public? false
    end

    attribute :verified_at, :utc_datetime_usec do
      public? false
    end

    attribute :metadata, :map do
      allow_nil? false
      default %{}
      public? false
      sensitive? true
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end
end
