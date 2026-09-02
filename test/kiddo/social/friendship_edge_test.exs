defmodule Kiddo.Social.FriendshipEdgeTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.FriendshipEdge

  describe "read :read" do
    test "returns friends of a user" do
      user = generate(user())
      generate(profile(user))

      friend_a = generate(user())
      generate(profile(friend_a))

      friend_b = generate(user())
      generate(profile(friend_b))

      generate(friendship(user, friend_a))
      generate(friendship(friend_b, user))

      assert {:ok, edges} = Ash.read(FriendshipEdge, authorize?: false)

      assert length(edges) == 4

      assert Enum.any?(edges, fn edge ->
               edge.user_id == user.id && edge.friend_id == friend_a.id
             end)

      assert Enum.any?(edges, fn edge ->
               edge.user_id == friend_a.id && edge.friend_id == user.id
             end)

      assert Enum.any?(edges, fn edge ->
               edge.user_id == user.id && edge.friend_id == friend_b.id
             end)

      assert Enum.any?(edges, fn edge ->
               edge.user_id == friend_b.id && edge.friend_id == user.id
             end)
    end
  end
end
