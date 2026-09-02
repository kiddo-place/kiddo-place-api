defmodule Kiddo.Events.Handlers.FriendRequestCreatedTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.FriendRequest
  alias Kiddo.Notifications.Notification

  test "creates a notification for the friend request's recipient" do
    sender = generate(user())
    generate(profile(sender))
    recipient = generate(user())
    generate(profile(recipient))
    friend_request = generate(friend_request(sender, recipient))

    event =
      generate(
        event(
          type: "friend_request.created",
          aggregate_id: friend_request.id,
          dedupe_key: FriendRequest.created_event_dedupe_key(friend_request),
          payload: FriendRequest.event_payload(friend_request),
          actor_id: sender.id
        )
      )

    assert :ok = Kiddo.Events.Handlers.FriendRequestCreated.handle(event)

    assert {:ok, [notification]} = Ash.read(Notification, authorize?: false)
    sent_recipients = [notification.recipient_id]
    expected_recipients = [recipient.id]
    assert sent_recipients == expected_recipients
  end

  test "creates the notification in the recipient's locale" do
    sender = generate(user())
    generate(profile(sender))
    recipient = generate(user(locale: "de"))
    generate(profile(recipient))
    friend_request = generate(friend_request(sender, recipient))

    event =
      generate(
        event(
          type: "friend_request.created",
          aggregate_id: friend_request.id,
          dedupe_key: FriendRequest.created_event_dedupe_key(friend_request),
          payload: FriendRequest.event_payload(friend_request),
          actor_id: sender.id
        )
      )

    assert :ok = Kiddo.Events.Handlers.FriendRequestCreated.handle(event)

    assert {:ok, [notification]} = Ash.read(Notification, authorize?: false)
    assert notification.title == "Neue Freundschaftsanfrage"
    assert notification.body == "Du hast eine neue Freundschaftsanfrage."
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
          type: "friend_request.created",
          aggregate_id: friend_request.id,
          dedupe_key: FriendRequest.created_event_dedupe_key(friend_request),
          payload: %{
            recipient_id: nil,
            friend_request_id: nil
          },
          actor_id: sender.id
        )
      )

    assert {:error, {:invalid_event_payload, "friend_request.created"}} =
             Kiddo.Events.Handlers.FriendRequestCreated.handle(event)
  end
end
