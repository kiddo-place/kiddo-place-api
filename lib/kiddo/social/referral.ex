defmodule Kiddo.Social.Referral do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "referrals"
    repo Kiddo.Repo

    references do
      reference :user, on_delete: :nilify, index?: true
      reference :inviter, on_delete: :nilify, index?: true
    end
  end

  actions do
    read :read do
      public? false
      primary? true
    end

    create :create do
      public? false
      primary? true
      accept [:user_id, :inviter_id]
    end
  end

  policies do
    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    create_timestamp :created_at do
      public? true
    end

    update_timestamp :updated_at do
      public? true
    end
  end

  relationships do
    belongs_to :inviter, Kiddo.Accounts.User do
      allow_nil? true
      public? false
    end

    belongs_to :user, Kiddo.Accounts.User do
      allow_nil? true
      public? false
    end
  end
end
