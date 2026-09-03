defmodule Kiddo.Notifications.Types.ActivityCreatedTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Social.Activity
  alias Kiddo.Notifications.Types.ActivityCreated

  import Kiddo.Generator

  describe "prepare" do
    test "contains all attributes" do
      author = generate(user())
      generate(profile(author, display_name: "Tester", kids: []))
      place = generate(place(name: "Testplatz"))
      activity = generate(activity(author, place_id: place.id))

      activity =
        Ash.reload!(activity, load: [:place, author: [:friends, :profile]], authorize?: false)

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

      attributes = ActivityCreated.prepare(event, author, activity)

      assert attributes.title == "A friend is active"
      assert attributes.body == "Tester just checked in at Testplatz."
      assert attributes.category == :activity_created
      assert attributes.channel == "friend_activity"
      assert attributes.payload == %{}
      assert attributes.link == "/activities/#{activity.id}"
      assert attributes.dedupe_key == "#{event.dedupe_key}:#{author.id}"
      assert attributes.event_id == event.id

      # in reality we wouldn't send the notification to the author
      assert attributes.recipient_id == author.id
    end
  end

  test "supports kids" do
    author = generate(user())
    generate(profile(author, display_name: "Tester", kids: ["Foo", "Bar"]))
    place = generate(place(name: "Testplatz"))
    activity = generate(activity(author, place_id: place.id))

    activity =
      Ash.reload!(activity, load: [:place, author: [:friends, :profile]], authorize?: false)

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

    attributes = ActivityCreated.prepare(event, author, activity)

    assert attributes.title == "A friend is active"
    assert attributes.body == "Tester just checked in at Testplatz with Foo, Bar."
  end

  test "supports de locale" do
    author = generate(user(locale: "de"))
    generate(profile(author, display_name: "Tester", kids: []))
    place = generate(place(name: "Testplatz"))
    activity = generate(activity(author, place_id: place.id))

    activity =
      Ash.reload!(activity, load: [:place, author: [:friends, :profile]], authorize?: false)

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

    attributes = ActivityCreated.prepare(event, author, activity)

    assert attributes.title == "Ein Freund ist aktiv"
    assert attributes.body == "Tester ist gerade bei Testplatz."

    # in reality we wouldn't send the notification to the author
    assert attributes.recipient_id == author.id
  end

  test "supports de locale with kids" do
    author = generate(user(locale: "de"))
    generate(profile(author, display_name: "Tester", kids: ["Foo", "Bar"]))
    place = generate(place(name: "Testplatz"))
    activity = generate(activity(author, place_id: place.id))

    activity =
      Ash.reload!(activity, load: [:place, author: [:friends, :profile]], authorize?: false)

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

    attributes = ActivityCreated.prepare(event, author, activity)

    assert attributes.title == "Ein Freund ist aktiv"
    assert attributes.body == "Tester ist gerade bei Testplatz mit Foo, Bar."

    # in reality we wouldn't send the notification to the author
    assert attributes.recipient_id == author.id
  end
end
