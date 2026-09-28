defmodule Kiddo.Accounts.ProfileTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.Profile
  alias Kiddo.Social.{FriendCode, FriendRequest, Referral}
  alias Kiddo.Events.Event

  describe "create :create" do
    setup do
      inviter = generate(user())
      generate(profile(inviter))
      invite_code = generate(friend_code(inviter))

      %{invite_code: invite_code.code, inviter: inviter}
    end

    test "creates a profile for the actor", %{invite_code: invite_code} do
      user = generate(user())

      assert {:ok, profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: [], invite_code: invite_code},
                 action: :create,
                 actor: user
               )

      assert profile.user_id == user.id
      assert profile.display_name == "Batman"
      assert profile.kids == []

      assert {:ok, [friend_code]} = Ash.read(FriendCode, actor: user)
      assert friend_code.owner_id == user.id
      assert String.length(friend_code.code) == 6
    end

    test "creates a friend code for the actor", %{invite_code: invite_code} do
      user = generate(user())

      assert {:ok, _profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: [], invite_code: invite_code},
                 action: :create,
                 actor: user
               )

      assert {:ok, [friend_code]} = Ash.read(FriendCode, actor: user)
      assert friend_code.owner_id == user.id
      assert String.length(friend_code.code) == 6
    end

    test "sends a friend request to the invite code", %{
      invite_code: invite_code,
      inviter: inviter
    } do
      user = generate(user())

      assert {:ok, _profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: [], invite_code: invite_code},
                 action: :create,
                 actor: user
               )

      assert {:ok, [friend_request]} = Ash.read(FriendRequest, authorize?: false)
      assert friend_request.sender_id == user.id
      assert friend_request.recipient_id == inviter.id
      assert friend_request.status == :pending
    end

    test "creates a referral resource to store the invitation", %{
      invite_code: invite_code,
      inviter: inviter
    } do
      user = generate(user())

      assert {:ok, _profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: [], invite_code: invite_code},
                 action: :create,
                 actor: user
               )

      assert {:ok, [referral]} = Ash.read(Referral, authorize?: false)
      assert referral.user_id == user.id
      assert referral.inviter_id == inviter.id
    end

    test "allows the static invite code without sending a friend request" do
      user = generate(user())

      assert {:ok, _profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: [], invite_code: "HEYKIDDO"},
                 action: :create,
                 actor: user
               )

      assert {:ok, []} = Ash.read(FriendRequest, authorize?: false)
      assert {:ok, []} = Ash.read(Referral, authorize?: false)
    end

    test "can only create one profile", %{invite_code: invite_code} do
      user = generate(user())
      attrs = %{display_name: "Batman", kids: [], invite_code: invite_code}

      assert {:ok, _profile} = Ash.create(Profile, attrs, action: :create, actor: user)

      assert {:error,
              %Ash.Error.Invalid{
                errors: [
                  %Ash.Error.Changes.InvalidAttribute{
                    field: :user_id,
                    message: "has already been taken"
                  }
                ]
              }} =
               Ash.create(Profile, attrs, action: :create, actor: user)
    end

    test "requires a display_name", %{invite_code: invite_code} do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :display_name}]
              }} =
               Ash.create(
                 Profile,
                 %{kids: [], invite_code: invite_code},
                 action: :create,
                 actor: user
               )
    end

    test "requires kids", %{invite_code: invite_code} do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :kids}]
              }} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", invite_code: invite_code},
                 action: :create,
                 actor: user
               )
    end

    test "requires an invite code" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :invite_code}]
              }} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: []},
                 action: :create,
                 actor: user
               )
    end

    test "rejects an invalid invite code and rolls back the profile" do
      user = generate(user())

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: [], invite_code: "INVALID"},
                 action: :create,
                 actor: user
               )

      assert {:ok, nil} =
               Ash.get(Profile, %{user_id: user.id}, authorize?: false, not_found_error?: false)

      assert {:ok, nil} =
               Ash.get(FriendCode, %{owner_id: user.id},
                 authorize?: false,
                 not_found_error?: false
               )

      assert {:ok, []} = Ash.read(FriendRequest, authorize?: false)
    end

    test "records a profile.created event" do
      user = generate(user())

      assert {:ok, profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: [], invite_code: "HEYKIDDO"},
                 action: :create,
                 actor: user
               )

      profile_id = profile.id
      user_id = user.id

      assert {:ok,
              [
                %Event{
                  type: "profile.created",
                  aggregate_id: ^profile_id,
                  dedupe_key: "profile.created:" <> ^profile_id,
                  actor_id: ^user_id,
                  payload: %{
                    "profile_id" => ^profile_id,
                    "display_name" => "Batman",
                    "user_id" => ^user_id
                  }
                }
              ]} = Ash.read(Event)
    end
  end

  describe "read :read" do
    test "returns the actor's profile" do
      user = generate(user())
      created_profile = generate(profile(user))

      assert {:ok, [profile]} = Ash.read(Profile, actor: user)
      assert profile.id == created_profile.id
    end

    test "only lists the actor's profiles" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())

      assert {:ok, []} = Ash.read(Profile, actor: user_b)
    end

    test "cannot read an unrelated user's profile" do
      user_a = generate(user())
      profile_user_a = generate(profile(user_a))
      user_b = generate(user())

      assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
               Ash.get(Profile, profile_user_a.id, actor: user_b)
    end

    test "returns the friend request's sender profile to a recipient" do
      sender = generate(user())
      sender_profile = generate(profile(sender, display_name: "Batman", kids: ["Robin"]))
      recipient = generate(user())
      generate(profile(recipient))
      generate(friend_request(sender, recipient))

      assert {:ok, %Profile{display_name: "Batman", kids: ["Robin"]}} =
               Ash.get(Profile, sender_profile.id, actor: recipient)
    end

    test "returns a profile to a friendship participant" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      recipient_profile = generate(profile(recipient))
      generate(friendship(requester, recipient))

      assert {:ok, profile} = Ash.get(Profile, recipient_profile.id, actor: requester)
      assert profile.id == recipient_profile.id
    end
  end

  describe "update :update" do
    test "updates a profile" do
      user = generate(user())
      profile = generate(profile(user))

      assert {:ok, updated_profile} =
               Ash.update(
                 profile,
                 %{display_name: "Not Batman"},
                 action: :update,
                 actor: user
               )

      assert updated_profile.display_name == "Not Batman"
    end

    test "cannot update another user's profile" do
      user_a = generate(user())
      profile_user_a = generate(profile(user_a))
      user_b = generate(user())

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(
                 profile_user_a,
                 %{display_name: "Not Batman"},
                 action: :update,
                 actor: user_b
               )

      assert {:ok, unchanged_profile} =
               Ash.get(Profile, profile_user_a.id, authorize?: false)

      assert unchanged_profile.display_name == "Batman"
    end

    test "cannot update a profile of a friend request recipient" do
      sender = generate(user())
      generate(profile(sender, display_name: "Batman", kids: ["Robin"]))
      recipient = generate(user())
      profile_recipient = generate(profile(recipient))
      generate(friend_request(sender, recipient))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(
                 profile_recipient,
                 %{display_name: "Not Batman"},
                 action: :update,
                 actor: sender
               )
    end

    test "cannot update a profile of a friendship participant" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      recipient_profile = generate(profile(recipient))
      generate(friendship(requester, recipient))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(
                 recipient_profile,
                 %{display_name: "Not Batman"},
                 action: :update,
                 actor: requester
               )
    end
  end
end
