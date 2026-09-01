defmodule Kiddo.Events.Handlers.ActivityCreatedTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Social.Activity
  alias Kiddo.Notifications.Notification

  test "creates a notification for each activity author's friend" do
    author = generate(user())
    friend_a = generate(user())
    friend_b = generate(user())
    generate(friendship(author, friend_a))
    generate(friendship(friend_b, author))
    activity = generate(activity(author))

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

    assert :ok = Kiddo.Events.Handlers.ActivityCreated.handle(event)

    assert {:ok, notifications} = Ash.read(Notification, authorize?: false)
    sent_recipients = Enum.sort(Enum.map(notifications, & &1.recipient_id))
    expected_recipients = Enum.sort([friend_a.id, friend_b.id])
    assert sent_recipients == expected_recipients
  end

  test "fails with an incorrect payload" do
    author = generate(user())
    friend_a = generate(user())
    friend_b = generate(user())
    generate(friendship(author, friend_a))
    generate(friendship(friend_b, author))
    activity = generate(activity(author))

    event =
      generate(
        event(
          type: "activity.created",
          aggregate_id: activity.id,
          dedupe_key: Activity.created_event_dedupe_key(activity),
          payload: %{
            "activity_id" => nil,
            "author_id" => nil
          },
          actor_id: author.id
        )
      )

    assert {:error, {:invalid_event_payload, "activity.created"}} =
             Kiddo.Events.Handlers.ActivityCreated.handle(event)
  end
end
