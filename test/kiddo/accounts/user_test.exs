defmodule Kiddo.Accounts.UserTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.User

  describe "read :me" do
    test "returns the current user without a profile" do
      user = generate(user())

      assert {:ok, [me]} = Ash.read(User, action: :me, actor: user, domain: Kiddo.Accounts)

      assert me.id == user.id
      assert is_nil(me.profile)
    end

    test "returns the current user with a profile" do
      user = generate(user())
      profile = generate(profile(user))

      assert {:ok, [me]} = Ash.read(User, action: :me, actor: user, domain: Kiddo.Accounts)
      assert me.profile.id == profile.id
    end

    test "fails without an actor" do
      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.read(User, action: :me, actor: nil, domain: Kiddo.Accounts)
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
end
