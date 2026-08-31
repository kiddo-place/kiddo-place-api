defmodule Kiddo.Social.FriendRequestTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.{FriendRequest, Friendship}
  alias Kiddo.Events.Event

  describe "create :send" do
    test "creates a pending friend request with the recipient's friend code" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      friend_code = generate(friend_code(recipient))

      assert {:ok, request} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: friend_code.code},
                 action: :send,
                 actor: sender
               )

      assert request.sender_id == sender.id
      assert request.recipient_id == recipient.id
      assert request.status == :pending
      assert request.responded_at == nil
    end

    test "rejects an invalid friend code" do
      sender = generate(user())
      generate(profile(sender))

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: "INVALID234"},
                 action: :send,
                 actor: sender
               )
    end

    test "rejects sending a request to yourself" do
      user = generate(user())
      generate(profile(user))
      friend_code = generate(friend_code(user))

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: friend_code.code},
                 action: :send,
                 actor: user
               )
    end

    test "rejects a second pending request in either direction" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      recipient_friend_code = generate(friend_code(recipient, code: "RECIEP"))
      sender_friend_code = generate(friend_code(sender, code: "SENDER"))

      assert {:ok, _request} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: recipient_friend_code.code},
                 action: :send,
                 actor: sender
               )

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: recipient_friend_code.code},
                 action: :send,
                 actor: sender
               )

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: sender_friend_code.code},
                 action: :send,
                 actor: sender
               )
    end

    test "allows a new request after an ignored request" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      friend_code = generate(friend_code(recipient))
      first_request = generate(friend_request(sender, recipient))

      assert {:ok, _ignored_request} =
               Ash.update(first_request, %{}, action: :ignore, actor: recipient)

      assert {:ok, second_request} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: friend_code.code},
                 action: :send,
                 actor: sender
               )

      assert second_request.id != first_request.id
      assert second_request.status == :pending
    end

    test "records a friend_request.created event" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      friend_code = generate(friend_code(recipient))

      assert {:ok, request} =
               Ash.create(
                 FriendRequest,
                 %{friend_code: friend_code.code},
                 action: :send,
                 actor: sender
               )

      request_id = request.id
      sender_id = sender.id
      recipient_id = recipient.id

      assert {:ok,
              [
                %Event{
                  type: "friend_request.created",
                  aggregate_id: ^request_id,
                  dedupe_key: "friend_request.created:" <> ^request_id,
                  actor_id: ^sender_id,
                  payload: %{
                    "friendship_id" => nil,
                    "friend_request_id" => ^request_id,
                    "sender_id" => ^sender_id,
                    "recipient_id" => ^recipient_id
                  }
                }
              ]} = Ash.read(Event)
    end
  end

  describe "read :read" do
    test "returns a requests for the sender" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:ok, [sender_request]} = Ash.read(FriendRequest, actor: sender)
      assert sender_request.id == request.id
    end

    test "returns a requests for the recipient" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:ok, [recipient_request]} = Ash.read(FriendRequest, actor: recipient)
      assert recipient_request.id == request.id
    end
  end

  describe "update :accept" do
    test "accepts the request and creates a friendship" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:ok, accepted_request} =
               Ash.update(request, %{}, action: :accept, actor: recipient)

      assert accepted_request.status == :accepted
      assert %DateTime{} = accepted_request.responded_at
      assert accepted_request.friendship_id != nil

      assert {:ok, [friendship]} = Ash.read(Friendship, authorize?: false)
      assert friendship.requester_id == sender.id
      assert friendship.recipient_id == recipient.id
      assert friendship.id == accepted_request.friendship_id
    end

    test "can only be accepted by the recipient" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(request, %{}, action: :accept, actor: sender)
    end

    test "records a friend_request.accepted event" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:ok, accepted_request} =
               Ash.update(request, %{}, action: :accept, actor: recipient)

      request_id = request.id
      sender_id = sender.id
      recipient_id = recipient.id
      friendship_id = accepted_request.friendship_id

      assert {:ok,
              [
                %Event{
                  type: "friend_request.accepted",
                  aggregate_id: ^request_id,
                  dedupe_key: "friend_request.accepted:" <> ^request_id,
                  actor_id: ^recipient_id,
                  payload: %{
                    "friendship_id" => ^friendship_id,
                    "friend_request_id" => ^request_id,
                    "sender_id" => ^sender_id,
                    "recipient_id" => ^recipient_id
                  }
                }
              ]} = Ash.read(Event)
    end
  end

  describe "update :ignore" do
    test "ignores the request without creating a friendship" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:ok, ignored_request} =
               Ash.update(request, %{}, action: :ignore, actor: recipient)

      assert ignored_request.status == :ignored
      assert %DateTime{} = ignored_request.responded_at
      assert {:ok, []} = Ash.read(Friendship, authorize?: false)

      assert {:ok, retained_request} =
               Ash.get(FriendRequest, request.id, authorize?: false)

      assert retained_request.status == :ignored
    end

    test "clears the friendship reference when the friendship is removed" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:ok, accepted_request} =
               Ash.update(request, %{}, action: :accept, actor: recipient)

      friendship = Ash.get!(Friendship, accepted_request.friendship_id, authorize?: false)
      assert :ok = Ash.destroy(friendship, action: :remove, actor: sender)

      assert {:ok, retained_request} =
               Ash.get(FriendRequest, request.id, authorize?: false)

      assert retained_request.status == :accepted
      assert retained_request.friendship_id == nil
    end

    test "can only be ignored by the recipient" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(request, %{}, action: :ignore, actor: sender)
    end

    test "cannot ignore the request after it was accepted" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      assert {:ok, accepted_request} =
               Ash.update(request, %{}, action: :accept, actor: recipient)

      assert {:error, %Ash.Error.Invalid{}} =
               Ash.update(accepted_request, %{}, action: :ignore, actor: recipient)
    end
  end
end
