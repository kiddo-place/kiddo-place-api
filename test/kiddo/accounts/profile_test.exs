defmodule Kiddo.Accounts.ProfileTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.Profile
  alias Kiddo.Social.FriendCode

  describe "create :create" do
    test "creates a profile for the actor" do
      user = generate(user())

      assert {:ok, profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", locale: "en", kids: []},
                 action: :create,
                 actor: user
               )

      assert profile.user_id == user.id
      assert profile.display_name == "Batman"
      assert profile.locale == "en"
      assert profile.kids == []

      assert {:ok, [friend_code]} = Ash.read(FriendCode, actor: user)
      assert friend_code.owner_id == user.id
      assert String.length(friend_code.code) == 6
    end

    test "creates a friend code for the actor" do
      user = generate(user())

      assert {:ok, _profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", locale: "en", kids: []},
                 action: :create,
                 actor: user
               )

      assert {:ok, [friend_code]} = Ash.read(FriendCode, actor: user)
      assert friend_code.owner_id == user.id
      assert String.length(friend_code.code) == 6
    end

    test "can only create one profile" do
      user = generate(user())
      attrs = %{display_name: "Batman", locale: "en", kids: []}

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

    test "requires a display_name" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :display_name}]
              }} =
               Ash.create(
                 Profile,
                 %{locale: "en", kids: []},
                 action: :create,
                 actor: user
               )
    end

    test "requires a locale" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :locale}]
              }} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: []},
                 action: :create,
                 actor: user
               )
    end

    test "requires kids" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :kids}]
              }} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", locale: "en"},
                 action: :create,
                 actor: user
               )
    end
  end

  describe "read :read" do
    test "returns the actor's profile" do
      user = generate(user())
      created_profile = generate(profile(user))

      assert {:ok, [profile]} = Ash.read(Profile, actor: user)
      assert profile.id == created_profile.id
    end

    test "cannot read another user's profile" do
      user_a = generate(user())
      profile_user_a = generate(profile(user_a))
      user_b = generate(user())

      assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
               Ash.get(Profile, profile_user_a.id,
                 actor: user_b,
                 domain: Kiddo.Accounts
               )
    end

    test "only lists the actor's profiles" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())

      assert {:ok, []} = Ash.read(Profile, actor: user_b)
    end
  end

  describe "read :read_public" do
    test "returns only fields that are public to a friend request recipient" do
      sender = generate(user())
      generate(profile(sender, display_name: "Batman", locale: "de", kids: ["Robin"]))
      recipient = generate(user())
      generate(profile(recipient))
      generate(friend_request(sender, recipient))

      assert {:ok, [profile]} = Ash.read(Profile, action: :read_public, actor: recipient)

      assert profile.display_name == "Batman"
      assert profile.kids == ["Robin"]
      assert %Ash.NotLoaded{} = profile.locale
    end

    test "returns a profile to a friendship participant" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      recipient_profile = generate(profile(recipient))
      generate(friendship(requester, recipient))

      assert {:ok, [profile]} = Ash.read(Profile, action: :read_public, actor: requester)
      assert profile.id == recipient_profile.id
    end

    test "does not return profiles to unrelated actors" do
      profile_user = generate(user())
      profile = generate(profile(profile_user))
      actor = generate(user())
      generate(profile(actor))

      assert {:ok, []} = Ash.read(Profile, action: :read_public, actor: actor)

      assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
               Ash.get(Profile, profile.id,
                 action: :read_public,
                 actor: actor,
                 domain: Kiddo.Accounts
               )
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
               Ash.get(Profile, profile_user_a.id, domain: Kiddo.Accounts, authorize?: false)

      assert unchanged_profile.display_name == "Batman"
    end
  end
end
