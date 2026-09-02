defmodule KiddoWeb.Api.ErrorApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

  describe "localized AshJsonApi errors" do
    test "prefers the user locale over the accept-language header" do
      user = generate(user(locale: "de"))

      Kiddo.Places
      |> get(
        "/places?latitude=50.9251&longitude=6.9631&radius_meters=1000",
        status: 403,
        actor: user,
        headers: [{"accept-language", "en"}],
        router: @router
      )
      |> assert_has_error(%{
        "code" => "profile_required",
        "detail" => "Vor dieser Aktion muss ein Profil erstellt werden."
      })
      |> assert_response_header_equals("content-language", "de")
    end

    test "uses the accept-language header without a user locale" do
      user = generate(user())

      Kiddo.Places
      |> get(
        "/places?latitude=50.9251&longitude=6.9631&radius_meters=1000",
        status: 403,
        actor: user,
        headers: [{"accept-language", "de;q=1.0,en;q=0.5"}],
        router: @router
      )
      |> assert_has_error(%{
        "code" => "profile_required",
        "detail" => "Vor dieser Aktion muss ein Profil erstellt werden."
      })
      |> assert_response_header_equals("content-language", "de")
    end

    test "falls back to the default locale with an unsupported user locale" do
      user = generate(user(locale: "fr"))

      Kiddo.Places
      |> get(
        "/places?latitude=50.9251&longitude=6.9631&radius_meters=1000",
        status: 403,
        actor: user,
        headers: [{"accept-language", "de"}],
        router: @router
      )
      |> assert_has_error(%{
        "code" => "profile_required",
        "detail" => "A profile must be created before this action can be performed."
      })
      |> assert_response_header_equals("content-language", "en")
    end

    test "falls back to the default locale en" do
      user = generate(user())
      generate(profile(user))

      Kiddo.Places
      |> get("/places", status: 400, actor: user, router: @router)
      |> assert_has_error(%{"code" => "required", "detail" => "is required"})
      |> assert_response_header_equals("content-language", "en")
    end

    test "translates an Ash invalid attribute detail" do
      user = generate(user(locale: "de"))
      generate(profile(user))
      place = generate(place())
      generate(activity(user, status: :active))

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
        headers: [{"accept-language", "en"}],
        router: @router
      )
      |> assert_has_error(%{
        "code" => "invalid_attribute",
        "detail" => "hat bereits eine aktive Aktivität"
      })
      |> assert_response_header_equals("content-language", "de")
    end
  end
end
