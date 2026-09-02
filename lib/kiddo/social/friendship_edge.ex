defmodule Kiddo.Social.FriendshipEdge do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "friendship_edges"
    repo Kiddo.Repo
    migrate? false
  end

  actions do
    defaults [:read]
  end

  policies do
    policy action(:read) do
      authorize_if expr(id == ^actor(:id))
      authorize_if relates_to_actor_via(:friends)
    end

    policy action_type(:read) do
      authorize_if relates_to_actor_via(:user)
      authorize_if relates_to_actor_via(:friend)
    end
  end

  attributes do
    attribute :friendship_id, :uuid do
      primary_key? true
      allow_nil? false
    end

    attribute :user_id, :uuid do
      primary_key? true
      allow_nil? false
    end

    attribute :friend_id, :uuid do
      allow_nil? false
    end
  end

  relationships do
    belongs_to :friendship, Kiddo.Social.Friendship do
      source_attribute :friendship_id
      define_attribute? false
      allow_nil? false
    end

    belongs_to :user, Kiddo.Accounts.User do
      source_attribute :user_id
      define_attribute? false
      allow_nil? false
    end

    belongs_to :friend, Kiddo.Accounts.User do
      source_attribute :friend_id
      define_attribute? false
      allow_nil? false
    end
  end
end
