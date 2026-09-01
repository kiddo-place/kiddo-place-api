defmodule Kiddo.Events.Handlers.FriendRequestAcceptedTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.FriendRequest
  alias Kiddo.Notifications.Notification

  test "creates a notification for the friend request's sender" do
    sender = generate(user())
    generate(profile(sender))
    recipient = generate(user())
    generate(profile(recipient))
    friendship = generate(friendship(sender, recipient))
    friend_request = generate(friend_request(sender, recipient, friendship_id: friendship.id))

    event =
      generate(
        event(
          type: "friend_request.accepted",
          aggregate_id: friend_request.id,
          dedupe_key: FriendRequest.accepted_event_dedupe_key(friend_request),
          payload: FriendRequest.event_payload(friend_request),
          actor_id: sender.id
        )
      )

    assert :ok = Kiddo.Events.Handlers.FriendRequestAccepted.handle(event)

    assert {:ok, [notification]} = Ash.read(Notification, authorize?: false)
    sent_recipients = [notification.recipient_id]
    expected_recipients = [sender.id]
    assert sent_recipients == expected_recipients
  end

  test "fails with an incorrect payload" do
    sender = generate(user())
    generate(profile(sender))
    recipient = generate(user())
    generate(profile(recipient))
    friend_request = generate(friend_request(sender, recipient))

    event =
      generate(
        event(
          type: "friend_request.accepted",
          aggregate_id: friend_request.id,
          dedupe_key: FriendRequest.accepted_event_dedupe_key(friend_request),
          payload: %{
            sender_id: nil,
            friendship_id: nil
          },
          actor_id: sender.id
        )
      )

    assert {:error, {:invalid_event_payload, "friend_request.accepted"}} =
             Kiddo.Events.Handlers.FriendRequestAccepted.handle(event)
  end
end
