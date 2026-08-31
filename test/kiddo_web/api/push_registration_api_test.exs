defmodule KiddoWeb.Api.PushRegistrationApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

  describe "POST /push_registrations" do
    test "creates a push registration for the current user" do
      user = generate(user())
      generate(profile(user))

      Kiddo.Notifications
      |> post(
        "/push_registrations",
        %{
          "data" => %{
            "type" => "push_registration",
            "attributes" => %{
              "installation_id" => "abc",
              "token" => "def",
              "platform" => "android"
            }
          }
        },
        status: 201,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "push_registration",
        "attributes" => %{
          "installation_id" => "abc",
          "platform" => "android"
        }
      })
    end

    test "upserts an existing push registration for the current user" do
      user = generate(user())
      generate(profile(user))
      generate(push_registration(user, installation_id: "existing"))

      Kiddo.Notifications
      |> post(
        "/push_registrations",
        %{
          "data" => %{
            "type" => "push_registration",
            "attributes" => %{
              "installation_id" => "existing",
              "token" => "xzy",
              "platform" => "android"
            }
          }
        },
        status: 201,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "push_registration",
        "attributes" => %{
          "installation_id" => "existing",
          "platform" => "android"
        }
      })
    end

    test "requires authentication" do
      Kiddo.Notifications
      |> post(
        "/push_registrations",
        %{
          "data" => %{
            "type" => "push_registration",
            "attributes" => %{
              "installation_id" => "abc",
              "token" => "dev",
              "platform" => "android"
            }
          }
        },
        status: 403,
        router: @router
      )
      |> assert_has_error(%{"code" => "profile_required"})
    end

    test "requires a profile" do
      user = generate(user())

      Kiddo.Notifications
      |> post(
        "/push_registrations",
        %{
          "data" => %{
            "type" => "push_registration",
            "attributes" => %{
              "installation_id" => "abc",
              "token" => "dev",
              "platform" => "android"
            }
          }
        },
        actor: user,
        status: 403,
        router: @router
      )
      |> assert_has_error(%{"code" => "profile_required"})
    end

    test "cannot update a push registration for another user" do
      user_a = generate(user())
      user_b = generate(user())
      generate(profile(user_b))
      generate(push_registration(user_a, installation_id: "existing"))

      Kiddo.Notifications
      |> post(
        "/push_registrations",
        %{
          "data" => %{
            "type" => "push_registration",
            "attributes" => %{
              "installation_id" => "existing",
              "token" => "xzy",
              "platform" => "android"
            }
          }
        },
        status: 409,
        actor: user_b,
        router: @router
      )
      |> assert_has_error(%{"code" => "conflict"})
    end
  end
end
