defmodule KiddoWeb.Api.ActivityEventApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

  describe "POST /activity_events" do
    test "creates an activity event" do
      user = generate(user())
      generate(profile(user))
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))
      user_id = user.id
      activity_id = activity.id

      Kiddo.Social
      |> post(
        "/activity_events",
        %{
          "data" => %{
            "type" => "activity_event",
            "attributes" => %{
              "activity_id" => activity.id,
              "kind" => "ended"
            }
          }
        },
        status: 201,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "activity_event",
        "attributes" => %{
          "author_id" => ^user_id,
          "activity_id" => ^activity_id,
          "kind" => "ended",
          "created_at" => created_at,
          "updated_at" => updated_at
        }
      })

      assert {:ok, _datetime, _offset} = DateTime.from_iso8601(created_at)
      assert {:ok, _datetime, _offset} = DateTime.from_iso8601(updated_at)
    end

    test "requires a profile" do
      user = generate(user())
      place = generate(place())
      activity = generate(activity(user, place_id: place.id))

      Kiddo.Social
      |> post(
        "/activity_events",
        %{
          "data" => %{
            "type" => "activity_event",
            "attributes" => %{
              "activity_id" => activity.id,
              "kind" => "ended"
            }
          }
        },
        status: 403,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{"code" => "profile_required"})
    end
  end
end
