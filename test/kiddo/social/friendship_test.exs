defmodule Kiddo.Social.FriendshipTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.Friendship

  describe "read :read" do
    test "returns friendships for the requester" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      friendship = generate(friendship(requester, recipient))

      assert {:ok, [requester_view]} = Ash.read(Friendship, actor: requester)
      assert requester_view.id == friendship.id
    end

    test "returns friendships for the recipient" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      friendship = generate(friendship(requester, recipient))

      assert {:ok, [recipient_view]} = Ash.read(Friendship, actor: recipient)
      assert recipient_view.id == friendship.id
    end

    test "does not return another user's friendships" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      generate(friendship(requester, recipient))
      other_user = generate(user())
      generate(profile(other_user))

      assert {:ok, []} = Ash.read(Friendship, actor: other_user)
    end
  end

  describe "create :create_from_request" do
    test "creates the friendship and retains the user roles" do
      requester = generate(user())
      recipient = generate(user())

      assert {:ok, friendship} =
               Ash.create(
                 Friendship,
                 %{requester_id: requester.id, recipient_id: recipient.id},
                 action: :create_from_request,
                 authorize?: false
               )

      assert friendship.requester_id == requester.id
      assert friendship.recipient_id == recipient.id
    end

    test "does not allow a self friendship" do
      user = generate(user())

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 Friendship,
                 %{requester_id: user.id, recipient_id: user.id},
                 action: :create_from_request,
                 authorize?: false
               )
    end

    test "does not allow the inverse friendship to be created" do
      requester = generate(user())
      recipient = generate(user())

      assert {:ok, _friendship} =
               Ash.create(
                 Friendship,
                 %{requester_id: requester.id, recipient_id: recipient.id},
                 action: :create_from_request,
                 authorize?: false
               )

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 Friendship,
                 %{requester_id: recipient.id, recipient_id: requester.id},
                 action: :create_from_request,
                 authorize?: false
               )
    end
  end

  describe "destroy :remove" do
    test "removes a friendship for a participant" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      friendship = generate(friendship(requester, recipient))

      assert :ok = Ash.destroy(friendship, action: :remove, actor: requester)

      assert {:ok, nil} =
               Ash.get(Friendship, friendship.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end

    test "cannot be removed by another user" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      other_user = generate(user())
      generate(profile(other_user))
      friendship = generate(friendship(requester, recipient))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.destroy(friendship, action: :remove, actor: other_user)
    end
  end
end
