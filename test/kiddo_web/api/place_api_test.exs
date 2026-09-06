defmodule KiddoWeb.Api.PlaceApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

  describe "GET /places" do
    test "returns published places within the requested radius" do
      user = generate(user())
      generate(profile(user))
      place = generate(place(latitude: 50.9251, longitude: 6.9631))
      place_id = place.id
      _outside_radius = generate(place(latitude: 51.0, longitude: 6.9631))
      _unlisted = generate(place(latitude: 50.9251, longitude: 6.9631, status: :unlisted))

      Kiddo.Places
      |> get(
        "/places?latitude=50.9251&longitude=6.9631&radius_meters=1000",
        status: 200,
        actor: user,
        router: @router
      )
      |> assert_data_matches([
        %{
          "id" => ^place_id,
          "type" => "place",
          "attributes" => %{
            "name" => "Trude-Herr-Park",
            "address" => %{
              "street" => "Zwirnerstraße",
              "street_number" => "16",
              "postal_code" => "50678",
              "city" => "Köln",
              "country" => "Germany"
            },
            "latitude" => 50.9251,
            "longitude" => 6.9631,
            "status" => "published",
            "attribution" => nil,
            "source" => nil
          }
        }
      ])
    end

    test "requires a profile" do
      user = generate(user())

      Kiddo.Places
      |> get(
        "/places?latitude=50.9251&longitude=6.9631&radius_meters=1000",
        status: 403,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{"code" => "profile_required"})
    end

    test "requires all geospatial query parameters" do
      user = generate(user())
      generate(profile(user))

      Kiddo.Places
      |> get("/places", status: 400, actor: user, router: @router)
      |> assert_has_error(%{"code" => "required"})
    end
  end
end
