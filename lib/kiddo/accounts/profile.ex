defmodule Kiddo.Accounts.Profile do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource, AshRateLimiter]

  alias Kiddo.Social.{FriendCode, FriendRequest, Referral}

  postgres do
    table "profiles"
    repo Kiddo.Repo

    references do
      reference :user, on_delete: :delete
    end
  end

  json_api do
    type "profile"
  end

  rate_limit do
    backend Kiddo.RateLimiter

    action :create,
      limit: 10,
      per: :timer.minutes(10),
      key: &Kiddo.RateLimiter.profile_creation_key/2,
      on: :before_transaction
  end

  def created_event_dedupe_key(%__MODULE__{id: id}) do
    "profile.created:#{id}"
  end

  def event_payload(%__MODULE__{} = profile) do
    %{
      "profile_id" => profile.id,
      "display_name" => profile.display_name,
      "user_id" => profile.user_id,
      "created_at" => profile.created_at
    }
  end

  actions do
    defaults [:read]

    create :create do
      primary? true
      accept [:display_name, :kids]
      argument :invite_code, :string, allow_nil?: false
      transaction? true
      change relate_actor(:user, allow_nil?: true)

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
                 with {:ok, friend_request} <-
                        Ash.create(
                          FriendRequest,
                          %{friend_code: invite_code},
                          action: :send,
                          scope: context
                        ),
                      {:ok, _referral} <-
                        Ash.create(
                          Referral,
                          %{
                            user_id: profile.user_id,
                            inviter_id: friend_request.recipient_id
                          },
                          action: :create,
                          scope: context
                        ) do
                   {:ok, profile}
                 end
               end
             end)

      change {Kiddo.Events.Changes.RecordEvent,
              type: "profile.created",
              dedupe_key: &__MODULE__.created_event_dedupe_key/1,
              payload: &__MODULE__.event_payload/1}
    end

    update :update do
      accept [:display_name, :kids]
    end
  end

  policies do
    policy action(:read) do
      authorize_if relates_to_actor_via(:user)
      authorize_if relates_to_actor_via([:sent_friend_requests, :recipient])
      authorize_if relates_to_actor_via([:user, :friends])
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
  end

  identities do
    identity :unique_user, [:user_id]
  end
end
