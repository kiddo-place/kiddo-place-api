defmodule Kiddo.Social.FriendCodeTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.FriendCode

  describe "create :create" do
    test "generates a code for the owner" do
      user = generate(user())
      generate(profile(user))

      assert {:ok, friend_code} =
               Ash.create(
                 FriendCode,
                 %{owner_id: user.id},
                 action: :create,
                 actor: user
               )

      assert friend_code.owner_id == user.id
      assert String.length(friend_code.code) == 6
      assert friend_code.code =~ ~r/^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]+$/
    end
  end

  describe "read :read" do
    test "returns the actor's friend code" do
      user = generate(user())
      generate(profile(user))
      friend_code = generate(friend_code(user))

      assert {:ok, [read_friend_code]} = Ash.read(FriendCode, actor: user)
      assert read_friend_code.id == friend_code.id
    end

    test "does not return another user's friend code" do
      user_a = generate(user())
      generate(profile(user_a))
      generate(friend_code(user_a))
      user_b = generate(user())
      generate(profile(user_b))

      assert {:ok, []} = Ash.read(FriendCode, actor: user_b)
    end
  end
end
