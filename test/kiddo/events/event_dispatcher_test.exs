defmodule Kiddo.Events.EventDispatcherTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Events.EventDispatcher
  alias Kiddo.Notifications.Notification
  alias Kiddo.Social.{Activity, FriendRequest}

  describe "as activity.created event" do
    test "creates a notification for all friends" do
      author = generate(user())
      generate(profile(author))
      place = generate(place())
      activity = generate(activity(author, place_id: place.id))

      friend_a = generate(user())
      friend_b = generate(user())
      _stranger = generate(user())
      generate(friendship(author, friend_a))
      generate(friendship(author, friend_b))

      event =
        generate(
          event(
            type: "activity.created",
            aggregate_id: activity.id,
            dedupe_key: Activity.created_event_dedupe_key(activity),
            payload: Activity.event_payload(activity),
            actor_id: author.id
          )
        )

      assert :ok = EventDispatcher.dispatch(event)
      assert {:ok, notifications} = Ash.read(Notification, authorize?: false)

      actual_recipient_ids = Enum.sort(Enum.map(notifications, & &1.recipient_id))
      expected_recipient_ids = Enum.sort([friend_a.id, friend_b.id])
      assert actual_recipient_ids == expected_recipient_ids
    end
  end

  describe "as friend_request.created event" do
    test "creates a notification for the recipient" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))

      request = generate(friend_request(sender, recipient))

      event =
        generate(
          event(
            type: "friend_request.created",
            aggregate_id: request.id,
            dedupe_key: FriendRequest.created_event_dedupe_key(request),
            payload: FriendRequest.event_payload(request),
            actor_id: sender.id
          )
        )

      assert :ok = EventDispatcher.dispatch(event)
      assert {:ok, notifications} = Ash.read(Notification, authorize?: false)

      actual_recipient_ids = Enum.sort(Enum.map(notifications, & &1.recipient_id))
      expected_recipient_ids = [recipient.id]
      assert actual_recipient_ids == expected_recipient_ids
    end
  end

  describe "as friend_request.accepted event" do
    test "creates a notification for the recipient" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))

      request = generate(friend_request(sender, recipient))

      event =
        generate(
          event(
            type: "friend_request.accepted",
            aggregate_id: request.id,
            dedupe_key: FriendRequest.accepted_event_dedupe_key(request),
            payload: FriendRequest.event_payload(request),
            actor_id: sender.id
          )
        )

      assert :ok = EventDispatcher.dispatch(event)
      assert {:ok, notifications} = Ash.read(Notification, authorize?: false)

      actual_recipient_ids = Enum.sort(Enum.map(notifications, & &1.recipient_id))
      expected_recipient_ids = [sender.id]
      assert actual_recipient_ids == expected_recipient_ids
    end
  end
end
