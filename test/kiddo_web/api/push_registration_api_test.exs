defmodule KiddoWeb.Api.PushRegistrationApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Notifications.PushRegistration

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
      generate(push_registration(user, installation_id: "existing", platform: :android))

      Kiddo.Notifications
      |> post(
        "/push_registrations",
        %{
          "data" => %{
            "type" => "push_registration",
            "attributes" => %{
              "installation_id" => "existing",
              "platform" => "ios"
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
          "platform" => "ios"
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

  describe "DELETE /push_registrations/:installation_id" do
    test "deletes the registration for the current user" do
      user = generate(user())
      push_reg = generate(push_registration(user, installation_id: "abc"))

      Kiddo.Notifications
      |> delete(
        "/push_registrations/#{push_reg.installation_id}",
        status: 200,
        actor: user,
        router: @router
      )

      assert {:ok, nil} =
               Ash.get(PushRegistration, push_reg.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end

    test "requires authentication" do
      Kiddo.Notifications
      |> delete("/push_registrations/abc", status: 403, router: @router)
      |> assert_has_error(%{"code" => "forbidden"})
    end
  end
end
