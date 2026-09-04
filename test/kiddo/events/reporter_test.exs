defmodule Kiddo.Events.Reporter.ReporterTest do
  use Kiddo.DataCase, async: false
  use Oban.Testing, repo: Kiddo.Repo

  import Kiddo.Generator

  alias Kiddo.Events.Reporter

  test "enqueues and runs a job" do
    author = generate(user())
    generate(profile(author))
    place = generate(place())
    activity = generate(activity(author, place_id: place.id))

    event =
      generate(
        event(
          type: "activity.created",
          aggregate_id: activity.id,
          dedupe_key: Kiddo.Social.Activity.created_event_dedupe_key(activity),
          payload: Kiddo.Social.Activity.event_payload(activity),
          actor_id: author.id
        )
      )

    assert :ok = Reporter.report(event)

    assert_enqueued worker: Reporter.Worker,
                    args: %{event_id: event.id}

    assert :ok = perform_job(Reporter.Worker, %{event_id: event.id})
  end
end
