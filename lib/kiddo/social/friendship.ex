defmodule Kiddo.Social.Friendship do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  postgres do
    table "friendships"
    repo Kiddo.Repo

    custom_indexes do
      index [:requester_id, :recipient_id]
    end

    custom_statements do
      statement :unique_friendship_pair do
        up """
        CREATE UNIQUE INDEX friendships_unique_pair_index
        ON friendships (LEAST(requester_id, recipient_id), GREATEST(requester_id, recipient_id));
        """

        down "DROP INDEX friendships_unique_pair_index;"
      end

      statement :friendship_edges_view do
        up """
        CREATE VIEW friendship_edges AS
          SELECT
            id AS friendship_id,
            requester_id AS user_id,
            recipient_id AS friend_id
          FROM friendships

          UNION ALL

          SELECT
            id AS friendship_id,
            recipient_id AS user_id,
            requester_id AS friend_id
          FROM friendships;
        """

        down "DROP VIEW IF EXISTS friendship_edges;"
      end
    end

    unique_index_names [
      {[:requester_id, :recipient_id], "friendships_unique_pair_index",
       "friendship already exists"}
    ]

    check_constraints do
      check_constraint :requester_id, "friendships_distinct_users",
        check: "requester_id <> recipient_id",
        message: "requester and recipient must be different users"
    end

    references do
      reference :requester, on_delete: :delete, index?: true
      reference :recipient, on_delete: :delete, index?: true
    end
  end

  json_api do
    type "friendship"
    always_include_linkage [:requester_profile, :recipient_profile]
    includes [:requester_profile, :recipient_profile]
  end

  actions do
    defaults [:read]

    read :get_by_participants do
      get? true
      public? false
      argument :requester_id, :uuid, allow_nil?: false
      argument :recipient_id, :uuid, allow_nil?: false

      filter expr(
               requester_id == ^arg(:requester_id) and
                 recipient_id == ^arg(:recipient_id)
             )
    end

    create :create_from_request do
      public? false
      accept [:requester_id, :recipient_id]
    end

    destroy :remove do
      public? true
    end
  end

  policies do
    bypass private_action?() do
      authorize_if always()
    end

    policy action_type(:read) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:requester)
      authorize_if relates_to_actor_via(:recipient)
    end

    policy action(:remove) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:requester)
      authorize_if relates_to_actor_via(:recipient)
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :requester_id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :recipient_id, :uuid do
      allow_nil? false
      public? true
    end

    create_timestamp :created_at do
      public? true
    end

    update_timestamp :updated_at do
      public? true
    end
  end

  relationships do
    belongs_to :requester, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? false
      public? false
    end

    belongs_to :recipient, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? false
      public? false
    end

    has_one :requester_profile, Kiddo.Accounts.Profile do
      source_attribute :requester_id
      destination_attribute :user_id
      public? true
    end

    has_one :recipient_profile, Kiddo.Accounts.Profile do
      source_attribute :recipient_id
      destination_attribute :user_id
      public? true
    end
  end
end
