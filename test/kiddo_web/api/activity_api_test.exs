defmodule KiddoWeb.Api.ActivityApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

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
            "attribution" => "",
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
            "attribution" => "",
            "latitude" => 50.9251,
            "longitude" => 6.9631,
            "name" => "Trude-Herr-Park",
            "source" => nil
          }
        }
      })

      assert place_id == snapshot_place_id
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
