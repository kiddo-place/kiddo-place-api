defmodule Kiddo.Accounts.Profile do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource, AshRateLimiter]

  alias Kiddo.Social.{FriendCode, FriendRequest}

  postgres do
    table "profiles"
    repo Kiddo.Repo
  end

  json_api do
    type "profile"
  end

  field_policies do
    field_policy :locale do
      authorize_if expr(user_id == ^actor(:id))
    end

    field_policy :* do
      authorize_if always()
    end
  end

  rate_limit do
    backend Kiddo.RateLimiter

    action :create,
      limit: 10,
      per: :timer.minutes(10),
      key: &Kiddo.RateLimiter.profile_creation_key/2,
      on: :before_transaction
  end

  actions do
    defaults [:read]

    read :read_public do
      public? true
      prepare build(select: [:id, :display_name, :kids])
    end

    create :create do
      primary? true
      accept [:display_name, :locale, :kids]
      argument :invite_code, :string, allow_nil?: false
      transaction? true
      change relate_actor(:user)

      change after_action(fn _changeset, profile, context ->
               case Ash.create(
                      FriendCode,
                      %{owner_id: profile.user_id},
                      action: :create,
                      scope: context
                    ) do
                 {:ok, _friend_code} ->
                   {:ok, profile}

                 {:error, error} ->
                   {:error, error}
               end
             end)

      change after_action(fn changeset, profile, context ->
               invite_code = Ash.Changeset.get_argument(changeset, :invite_code)

               if FriendCode.static_invite_code?(invite_code) do
                 {:ok, profile}
               else
                 Ash.create(
                   FriendRequest,
                   %{friend_code: invite_code},
                   action: :send,
                   scope: context
                 )
                 |> case do
                   {:ok, _friend_request} -> {:ok, profile}
                   {:error, error} -> {:error, error}
                 end
               end
             end)
    end

    update :update do
      accept [:display_name, :locale, :kids]
    end
  end

  policies do
    policy action(:read) do
      authorize_if relates_to_actor_via(:user)
    end

    policy action(:read_public) do
      authorize_if relates_to_actor_via([:sent_friend_requests, :recipient])
      authorize_if relates_to_actor_via([:friendships_as_requester, :recipient])
      authorize_if relates_to_actor_via([:friendships_as_recipient, :requester])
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

    has_many :sent_friend_requests, Kiddo.Social.FriendRequest do
      source_attribute :user_id
      destination_attribute :sender_id
      public? false
    end

    has_many :friendships_as_requester, Kiddo.Social.Friendship do
      source_attribute :user_id
      destination_attribute :requester_id
      public? false
    end

    has_many :friendships_as_recipient, Kiddo.Social.Friendship do
      source_attribute :user_id
      destination_attribute :recipient_id
      public? false
    end
  end

  identities do
    identity :unique_user, [:user_id]
  end
end
