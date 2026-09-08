defmodule Kiddo.Accounts.UserTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.User

  describe "read :me" do
    test "returns the current user without a profile" do
      user = generate(user())

      assert {:ok, [me]} = Ash.read(User, action: :me, actor: user)

      assert me.id == user.id
      assert is_nil(me.profile)
    end

    test "returns the current user with a profile" do
      user = generate(user())
      profile = generate(profile(user))

      assert {:ok, [me]} = Ash.read(User, action: :me, actor: user)
      assert me.profile.id == profile.id
    end

    test "fails without an actor" do
      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.read(User, action: :me, actor: nil)
    end
  end

  describe "action :find_or_create_from_identity" do
    test "finds a user with an existing identity" do
      user = generate(user())
      identity = generate(user_identity(user, strategy: "google"))

      # a second identity to test 1:n identity behavior
      generate(user_identity(user, strategy: "apple"))

      assert {:ok, found} =
               User
               |> Ash.ActionInput.for_action(
                 :find_or_create_from_identity,
                 %{"provider" => "google", "user_info" => %{"sub" => identity.uid}},
                 authorize?: false
               )
               |> Ash.run_action()

      assert found.id == user.id
      assert found.id == identity.user_id
    end

    test "creates a user with a new identity" do
      uid = Ecto.UUID.generate()

      assert {:ok, %User{id: user_id}} =
               User
               |> Ash.ActionInput.for_action(
                 :find_or_create_from_identity,
                 %{"provider" => "google", "user_info" => %{"sub" => uid}},
                 authorize?: false
               )
               |> Ash.run_action()

      assert {:ok, [%{strategy: "google", uid: ^uid, user_id: ^user_id}]} =
               Kiddo.Accounts.find_user_identity_by_strategy_and_uid("google", uid)
    end
  end

  describe "update :update" do
    test "updates a user" do
      user = generate(user())

      assert {:ok, updated_user} =
               Ash.update(
                 user,
                 %{locale: "de"},
                 action: :update,
                 actor: user
               )

      assert updated_user.locale == "de"
    end

    test "cannot update another user" do
      user_a = generate(user())
      _profile_user_a = generate(profile(user_a))
      user_b = generate(user())

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(
                 user_a,
                 %{locale: "de"},
                 action: :update,
                 actor: user_b
               )

      assert {:ok, unchanged_user} =
               Ash.get(User, user_a.id, authorize?: false)

      assert unchanged_user.locale == nil
    end
  end

  describe "destroy :destroy" do
    test "deletes a user" do
      user = generate(user())
      user_id = user.id

      assert :ok = Ash.destroy(user, action: :destroy, actor: user)

      assert {:ok, nil} = Ash.get(User, user_id, authorize?: false, not_found_error?: false)
    end
  end

  describe "relationship :friends" do
    test "returns a user's friends" do
      user = generate(user())
      friend_a = generate(user())
      friend_b = generate(user())
      _stranger = generate(user())
      generate(friendship(user, friend_a))
      generate(friendship(friend_b, user))

      user = Ash.reload!(user, load: [:friends], authorize?: false)

      assert length(user.friends) == 2

      actual_ids = user.friends |> Enum.map(& &1.id) |> Enum.sort()
      expected_ids = [friend_a.id, friend_b.id] |> Enum.sort()
      assert actual_ids == expected_ids
    end
  end
end
