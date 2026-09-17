defmodule KiddoWeb.Api.ActivityApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

  describe "GET /activities" do
    test "returns activities for the authenticated user" do
      user = generate(user())
      generate(profile(user))

      active_activity =
        generate(
          activity(user,
            note: "Bringt Eis mit!!1",
            status: :active,
            created_at: ~U[2026-08-30 12:01:00.00Z]
          )
        )

      active_activity_id = active_activity.id

      ended_activity =
        generate(
          activity(user,
            note: "Lasset geschmolzenes Glück herbeibringen!",
            status: :ended,
            created_at: ~U[2026-08-29 16:00:00.00Z]
          )
        )

      ended_activity_id = ended_activity.id

      Kiddo.Social
      |> get("/activities", status: 200, actor: user, router: @router)
      |> assert_data_matches([
        %{
          "id" => ^active_activity_id,
          "type" => "activity",
          "attributes" => %{
            "note" => "Bringt Eis mit!!1",
            "status" => "active"
          }
        },
        %{
          "id" => ^ended_activity_id,
          "type" => "activity",
          "attributes" => %{
            "note" => "Lasset geschmolzenes Glück herbeibringen!",
            "status" => "ended"
          }
        }
      ])
    end

    test "includes the author's profile" do
      user = generate(user())
      author_profile = generate(profile(user, display_name: "Batman", kids: ["Robin"]))
      activity = generate(activity(user))

      author_profile_id = author_profile.id
      activity_id = activity.id

      Kiddo.Social
      |> get(
        "/activities?include=author_profile",
        status: 200,
        actor: user,
        router: @router
      )
      |> assert_data_matches([
        %{
          "id" => ^activity_id,
          "relationships" => %{
            "author_profile" => %{
              "data" => %{"id" => ^author_profile_id, "type" => "profile"}
            }
          }
        }
      ])
      |> assert_has_matching_include(fn
        %{
          "id" => ^author_profile_id,
          "type" => "profile",
          "attributes" => attributes
        } ->
          attributes["display_name"] == "Batman" and attributes["kids"] == ["Robin"]

        _ ->
          false
      end)
    end

    test "returns activities of friends" do
      user = generate(user())
      generate(profile(user))
      friend_a = generate(user())
      generate(profile(friend_a))
      friend_b = generate(user())
      generate(profile(friend_b))

      generate(friendship(user, friend_a))
      generate(friendship(friend_b, user))

      my_activity =
        generate(
          activity(user,
            note: "Bringt Eis mit!!1",
            created_at: ~U[2026-08-30 12:01:00.00Z]
          )
        )

      my_activity_id = my_activity.id

      friend_a_activity =
        generate(
          activity(friend_a,
            note: "Lasset geschmolzenes Glück herbeibringen!",
            status: :ended,
            created_at: ~U[2026-08-29 16:00:00.00Z]
          )
        )

      friend_a_activity_id = friend_a_activity.id

      friend_b_activity =
        generate(
          activity(friend_b,
            note: "Dawg gimme some creamy deliciousness",
            status: :ended,
            created_at: ~U[2026-08-28 14:00:00.00Z]
          )
        )

      friend_b_activity_id = friend_b_activity.id

      Kiddo.Social
      |> get("/activities", status: 200, actor: user, router: @router)
      |> assert_data_matches([
        %{
          "id" => ^my_activity_id,
          "type" => "activity",
          "attributes" => %{
            "note" => "Bringt Eis mit!!1",
            "status" => "active"
          }
        },
        %{
          "id" => ^friend_a_activity_id,
          "type" => "activity",
          "attributes" => %{
            "note" => "Lasset geschmolzenes Glück herbeibringen!",
            "status" => "ended"
          }
        },
        %{
          "id" => ^friend_b_activity_id,
          "type" => "activity",
          "attributes" => %{
            "note" => "Dawg gimme some creamy deliciousness",
            "status" => "ended"
          }
        }
      ])
    end

    test "doesn't return stranger's activities" do
      user = generate(user())
      generate(profile(user))
      stranger = generate(user())
      generate(profile(stranger))

      my_activity =
        generate(
          activity(user,
            note: "Bringt Eis mit!!1",
            created_at: ~U[2026-08-30 12:01:00.00Z]
          )
        )

      my_activity_id = my_activity.id

      _stranger_activity =
        generate(
          activity(stranger,
            note: "Lasset geschmolzenes Glück herbeibringen!",
            status: :ended,
            created_at: ~U[2026-08-29 16:00:00.00Z]
          )
        )

      response =
        Kiddo.Social
        |> get("/activities", status: 200, actor: user, router: @router)
        |> assert_data_matches([
          %{
            "id" => ^my_activity_id,
            "type" => "activity",
            "attributes" => %{
              "note" => "Bringt Eis mit!!1",
              "status" => "active"
            }
          }
        ])

      assert length(response.resp_body["data"]) == 1
    end

    test "requires a profile" do
      user = generate(user())
      friend = generate(user())
      generate(profile(friend))
      generate(friendship(user, friend))

      generate(
        activity(friend,
          note: "Lasset geschmolzenes Glück herbeibringen!",
          status: :ended,
          created_at: ~U[2026-08-29 16:00:00.00Z]
        )
      )

      # user can still make a request but it won't return any activities
      response =
        Kiddo.Social
        |> get(
          "/activities",
          status: 200,
          actor: user,
          router: @router
        )
        |> assert_data_matches([])

      assert length(response.resp_body["data"]) == 0
    end
  end

  describe "GET /activities?filter[status]=:status" do
    setup do
      user = generate(user())
      generate(profile(user))
      friend_a = generate(user())
      generate(profile(friend_a))
      friend_b = generate(user())
      generate(profile(friend_b))

      generate(friendship(user, friend_a))
      generate(friendship(friend_b, user))

      generate(
        activity(user,
          note: "Bringt Eis mit!!1",
          status: :active,
          created_at: ~U[2026-08-30 12:01:00.00Z]
        )
      )

      generate(
        activity(friend_a,
          note: "Lasset geschmolzenes Glück herbeibringen!",
          status: :active,
          created_at: ~U[2026-08-29 16:00:00.00Z]
        )
      )

      generate(
        activity(friend_b,
          note: "Dawg gimme some creamy deliciousness",
          status: :ended,
          created_at: ~U[2026-08-28 14:00:00.00Z]
        )
      )

      %{user: user}
    end

    test "filters by active status", %{user: user} do
      response =
        Kiddo.Social
        |> get(
          "/activities?filter[status]=active&sort=-created_at",
          status: 200,
          actor: user,
          router: @router
        )
        |> assert_data_matches([
          %{
            "type" => "activity",
            "attributes" => %{
              "note" => "Bringt Eis mit!!1",
              "status" => "active"
            }
          },
          %{
            "type" => "activity",
            "attributes" => %{
              "note" => "Lasset geschmolzenes Glück herbeibringen!",
              "status" => "active"
            }
          }
        ])

      assert length(response.resp_body["data"]) == 2
    end

    test "filters by ended status", %{user: user} do
      response =
        Kiddo.Social
        |> get("/activities?filter[status]=ended", status: 200, actor: user, router: @router)
        |> assert_data_matches([
          %{
            "type" => "activity",
            "attributes" => %{
              "note" => "Dawg gimme some creamy deliciousness",
              "status" => "ended"
            }
          }
        ])

      assert length(response.resp_body["data"]) == 1
    end
  end

  describe "GET /activities/:id" do
    test "returns an activity for the authenticated user" do
      user = generate(user())
      generate(profile(user))

      activity =
        generate(
          activity(user,
            note: "Bringt Eis mit!!1",
            status: :active,
            created_at: ~U[2026-08-30 12:01:00.00Z]
          )
        )

      activity_id = activity.id

      Kiddo.Social
      |> get("/activities/#{activity_id}", status: 200, actor: user, router: @router)
      |> assert_data_matches(%{
        "id" => ^activity_id,
        "type" => "activity",
        "attributes" => %{
          "note" => "Bringt Eis mit!!1",
          "status" => "active"
        }
      })
    end

    test "returns an activity of a friend" do
      user = generate(user())
      generate(profile(user))
      friend = generate(user())
      generate(profile(friend))
      generate(friendship(user, friend))

      activity = generate(activity(friend))
      activity_id = activity.id

      Kiddo.Social
      |> get("/activities/#{activity_id}", status: 200, actor: user, router: @router)
      |> assert_data_matches(%{
        "id" => ^activity_id,
        "type" => "activity"
      })
    end

    test "includes a friend's profile" do
      user = generate(user())
      generate(profile(user))
      friend = generate(user())
      friend_profile = generate(profile(friend, display_name: "Robin", kids: []))
      generate(friendship(user, friend))
      activity = generate(activity(friend))

      friend_profile_id = friend_profile.id

      Kiddo.Social
      |> get(
        "/activities/#{activity.id}?include=author_profile",
        status: 200,
        actor: user,
        router: @router
      )
      |> assert_has_matching_include(fn
        %{
          "id" => ^friend_profile_id,
          "type" => "profile",
          "attributes" => attributes
        } ->
          attributes["display_name"] == "Robin" and attributes["kids"] == []

        _ ->
          false
      end)
    end

    test "cannot get an activity of a stranger" do
      user = generate(user())
      generate(profile(user))
      stranger = generate(user())
      generate(profile(stranger))

      activity = generate(activity(stranger))
      activity_id = activity.id

      Kiddo.Social
      |> get("/activities/#{activity_id}", status: 404, actor: user, router: @router)
      |> assert_has_error(%{"code" => "not_found"})
    end
  end

  describe "POST /activities" do
    test "creates an activity for an existing place" do
      user = generate(user())
      generate(profile(user))
      place = generate(place(latitude: 50.9251, longitude: 6.9631))
      place_id = place.id
      user_id = user.id

      Kiddo.Social
      |> post(
        "/activities",
        %{
          "data" => %{
            "type" => "activity",
            "attributes" => %{
              "place_id" => place.id,
              "note" => "Hello",
              "kids" => ["Robin"]
            }
          }
        },
        status: 201,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "activity",
        "attributes" => %{
          "author_id" => ^user_id,
          "place_id" => ^place_id,
          "place_snapshot" => %{
            "address" => %{
              "city" => "Köln",
              "country" => "Germany",
              "postal_code" => "50678",
              "region" => nil,
              "street" => "Zwirnerstraße",
              "street_number" => "16"
            },
            "attribution" => nil,
            "id" => ^place_id,
            "latitude" => 50.9251,
            "longitude" => 6.9631,
            "name" => "Trude-Herr-Park",
            "source" => nil
          },
          "note" => "Hello",
          "kids" => ["Robin"],
          "status" => "active",
          "ended_at" => nil
        }
      })
    end

    test "creates an activity for a new place" do
      user = generate(user())
      generate(profile(user))

      Kiddo.Social
      |> post(
        "/activities",
        %{
          "data" => %{
            "type" => "activity",
            "attributes" => %{
              "new_place" => %{
                "name" => "Trude-Herr-Park",
                "address" => %{
                  "street" => "Zwirnerstraße",
                  "street_number" => "16",
                  "postal_code" => "50678",
                  "city" => "Köln",
                  "country" => "Germany"
                },
                "latitude" => 50.9251,
                "longitude" => 6.9631
              },
              "note" => "Hello",
              "kids" => ["Robin"]
            }
          }
        },
        status: 201,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "activity",
        "attributes" => %{
          "place_id" => place_id,
          "place_snapshot" => %{
            "address" => %{
              "city" => "Köln",
              "country" => "Germany",
              "postal_code" => "50678",
              "region" => nil,
              "street" => "Zwirnerstraße",
              "street_number" => "16"
            },
            "id" => snapshot_place_id,
            "attribution" => nil,
            "latitude" => 50.9251,
            "longitude" => 6.9631,
            "name" => "Trude-Herr-Park",
            "source" => nil
          }
        }
      })

      assert place_id == snapshot_place_id
    end

    test "fails when the user has an active activity" do
      user = generate(user())
      _profile = generate(profile(user))
      place = generate(place())
      _existing_activity = generate(activity(user, status: :active))

      Kiddo.Social
      |> post(
        "/activities",
        %{
          "data" => %{
            "type" => "activity",
            "attributes" => %{
              "place_id" => place.id,
              "note" => "Hello",
              "kids" => ["Robin"]
            }
          }
        },
        status: 400,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{
        "code" => "invalid_attribute",
        "detail" => "already has an active activity"
      })
    end

    test "requires a profile" do
      user = generate(user())
      place = generate(place(latitude: 50.9251, longitude: 6.9631))

      Kiddo.Social
      |> post(
        "/activities",
        %{
          "data" => %{
            "type" => "activity",
            "attributes" => %{
              "place_id" => place.id,
              "note" => "Hello",
              "kids" => ["Robin"]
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
