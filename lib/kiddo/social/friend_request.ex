defmodule Kiddo.Social.FriendRequest do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  alias Kiddo.Social.Friendship

  postgres do
    table "friend_requests"
    repo Kiddo.Repo

    custom_indexes do
      index [:recipient_id, :status, {:desc, :created_at}]
      index [:sender_id, :status, {:desc, :created_at}]
      index [:sender_id, :recipient_id, :status]
    end

    custom_statements do
      # bidirectional unique index for pending requests, meaning when user_a sent
      # a request to user_b, user_b cannot send a request to user_a before the
      # request is accepted or ignored
      statement :unique_pending_friend_request_pair do
        up """
        CREATE UNIQUE INDEX friend_requests_unique_pending_pair_index
        ON friend_requests (LEAST(sender_id, recipient_id), GREATEST(sender_id, recipient_id))
        WHERE status = 'pending';
        """

        down "DROP INDEX friend_requests_unique_pending_pair_index;"
      end
    end

    unique_index_names [
      {[:sender_id, :recipient_id], "friend_requests_unique_pending_pair_index",
       "a pending friend request already exists"}
    ]

    check_constraints do
      check_constraint :sender_id, "friend_requests_distinct_users",
        check: "sender_id <> recipient_id",
        message: "sender and recipient must be different users"
    end

    references do
      reference :sender, on_delete: :delete, index?: true
      reference :recipient, on_delete: :delete, index?: true
      reference :friendship, on_delete: :nilify, index?: true
    end
  end

  json_api do
    type "friend_request"
    always_include_linkage [:sender_profile]
    includes [:sender_profile]
  end

  def created_event_dedupe_key(%__MODULE__{id: id}) do
    "friend_request.created:#{id}"
  end

  def accepted_event_dedupe_key(%__MODULE__{id: id}) do
    "friend_request.accepted:#{id}"
  end

  def event_payload(%__MODULE__{} = friend_request) do
    %{
      "friendship_id" => friend_request.friendship_id,
      "friend_request_id" => friend_request.id,
      "sender_id" => friend_request.sender_id,
      "recipient_id" => friend_request.recipient_id
    }
  end

  actions do
    defaults [:read]

    read :get_pending_by_participants do
      get? true
      public? false
      argument :sender_id, :uuid, allow_nil?: false
      argument :recipient_id, :uuid, allow_nil?: false

      filter expr(
               sender_id == ^arg(:sender_id) and
                 recipient_id == ^arg(:recipient_id) and
                 status == :pending
             )
    end

    create :send do
      primary? true
      accept []
      transaction? true
      argument :friend_code, :string, allow_nil?: false

      change relate_actor(:sender, allow_nil?: true)
      change Kiddo.Social.Changes.CreateFriendRequestWithCode

      change {Kiddo.Events.Changes.RecordEvent,
              type: "friend_request.created",
              dedupe_key: &__MODULE__.created_event_dedupe_key/1,
              payload: &__MODULE__.event_payload/1}
    end

    update :link_friendship do
      public? false
      accept [:friendship_id]
    end

    update :accept do
      accept []
      transaction? true
      require_atomic? false

      validate data_one_of(:status, [:pending]),
        message: "friend request has already been handled"

      change filter(expr(status == :pending))
      change set_attribute(:status, :accepted)
      change set_attribute(:responded_at, &DateTime.utc_now/0)

      # create the new friendship and store the new friendship.id in the friend
      # request as well. This allows us to see friend requests which were once
      # accepted, but the friendship was deleted.
      change after_action(fn _changeset, friend_request, context ->
               case Ash.create(
                      Friendship,
                      %{
                        requester_id: friend_request.sender_id,
                        recipient_id: friend_request.recipient_id
                      },
                      action: :create_from_request,
                      scope: context
                    ) do
                 {:ok, friendship} ->
                   Ash.update(
                     friend_request,
                     %{friendship_id: friendship.id},
                     action: :link_friendship,
                     scope: context
                   )

                 {:error, error} ->
                   {:error, error}
               end
             end)

      change {Kiddo.Events.Changes.RecordEvent,
              type: "friend_request.accepted",
              dedupe_key: &__MODULE__.accepted_event_dedupe_key/1,
              payload: &__MODULE__.event_payload/1}
    end

    update :ignore do
      accept []

      validate data_one_of(:status, [:pending]),
        message: "friend request has already been handled"

      change filter(expr(status == :pending))
      change set_attribute(:status, :ignored)
      change set_attribute(:responded_at, &DateTime.utc_now/0)
    end
  end

  policies do
    bypass private_action?() do
      authorize_if always()
    end

    policy action_type(:read) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:sender)
      authorize_if relates_to_actor_via(:recipient)
    end

    policy action(:send) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relating_to_actor(:sender)
    end

    policy action(:accept) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:recipient)
    end

    policy action(:ignore) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:recipient)
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :sender_id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :recipient_id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :status, :atom do
      allow_nil? false
      default :pending
      public? true
      constraints one_of: [:pending, :accepted, :ignored]
    end

    attribute :friendship_id, :uuid do
      allow_nil? true
      public? true
    end

    attribute :responded_at, :utc_datetime_usec do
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
    belongs_to :sender, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? false
      public? false
    end

    belongs_to :recipient, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? false
      public? false
    end

    belongs_to :friendship, Kiddo.Social.Friendship do
      define_attribute? false
      allow_nil? true
      public? false
    end

    has_one :sender_profile, Kiddo.Accounts.Profile do
      source_attribute :sender_id
      destination_attribute :user_id
      public? true
    end
  end
end
