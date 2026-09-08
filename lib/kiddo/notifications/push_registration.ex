defmodule Kiddo.Notifications.PushRegistration do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Notifications,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  postgres do
    table "push_registrations"
    repo Kiddo.Repo

    custom_indexes do
      index [:user_id, :status],
        name: "push_registrations_user_status_index"

      index [:status, :last_seen_at],
        name: "push_registrations_status_last_seen_at_index"
    end

    references do
      reference :user, on_delete: :delete
      # user_id is indexed via push_registrations_user_status_index
    end
  end

  json_api do
    type "push_registration"
  end

  actions do
    read :read do
      primary? true
      public? false
    end

    read :active_for_user do
      public? false
      argument :user_id, :uuid, allow_nil?: false

      filter expr(user_id == ^arg(:user_id) and status == :active)
    end

    read :by_installation_id do
      get? true
      public? true
      argument :installation_id, :string, allow_nil?: false

      filter expr(installation_id == ^arg(:installation_id))
    end

    create :create do
      public? true
      primary? true
      upsert? true
      upsert_identity :unique_installation
      accept [:installation_id, :platform]

      change relate_actor(:user, allow_nil?: true)

      # prevent that a user can update another user's installation
      change fn changeset, _context ->
        incoming_user_id = Ash.Changeset.get_attribute(changeset, :user_id)

        if is_nil(incoming_user_id) do
          changeset
        else
          Ash.Changeset.filter(changeset, expr(user_id == ^incoming_user_id))
        end
      end

      change set_attribute(:status, :active)
      change set_attribute(:last_seen_at, &DateTime.utc_now/0)
    end

    update :invalidate do
      public? false
      accept []

      change set_attribute(:status, :invalid)
    end

    destroy :destroy do
      public? true
    end
  end

  policies do
    policy action_type(:create) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relating_to_actor(:user)
    end

    policy [action(:by_installation_id), actor_present()] do
      authorize_if relates_to_actor_via(:user)
    end

    policy [action(:destroy), actor_present()] do
      authorize_if relates_to_actor_via(:user)
    end

    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :installation_id, :string do
      allow_nil? false
      public? true
    end

    attribute :status, :atom do
      allow_nil? false
      default :active
      public? false
      constraints one_of: [:active, :invalid]
    end

    attribute :platform, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:android, :ios]
    end

    attribute :last_seen_at, :utc_datetime_usec do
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
    identity :unique_installation, [:installation_id]
  end
end
