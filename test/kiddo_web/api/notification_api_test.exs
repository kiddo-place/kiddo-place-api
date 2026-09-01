defmodule KiddoWeb.Api.NotificationApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

  describe "GET /notifications" do
    test "returns notifications for the authenticated user" do
      user = generate(user())
      generate(profile(user))
      first = generate(notification(user, title: "First", body: "First body"))
      second = generate(notification(user, title: "Second", body: "Second body"))
      first_id = first.id
      second_id = second.id

      user_b = generate(user())
      generate(notification(user_b, title: "Nope", body: "Hidden"))

      Kiddo.Notifications
      |> get("/notifications", status: 200, actor: user, router: @router)
      |> assert_data_matches([
        %{
          "id" => ^first_id,
          "type" => "notification",
          "attributes" => %{
            "title" => "First",
            "body" => "First body"
          }
        },
        %{
          "id" => ^second_id,
          "type" => "notification",
          "attributes" => %{
            "title" => "Second",
            "body" => "Second body"
          }
        }
      ])
    end
  end

  describe "GET /notifications/:id" do
    test "returns a notification for the authenticated user" do
      user = generate(user())
      generate(profile(user))

      notification = generate(notification(user, title: "Hello", body: "World"))
      notification_id = notification.id

      Kiddo.Notifications
      |> get("/notifications/#{notification_id}", status: 200, actor: user, router: @router)
      |> assert_data_matches(%{
        "id" => ^notification_id,
        "type" => "notification",
        "attributes" => %{
          "title" => "Hello",
          "body" => "World"
        }
      })
    end

    test "cannot get a notification of another user" do
      user = generate(user())
      generate(profile(user))
      stranger = generate(user())
      generate(profile(stranger))

      notification = generate(notification(stranger, title: "Hello", body: "World"))
      notification_id = notification.id

      Kiddo.Social
      |> get("/notifications/#{notification_id}", status: 404, actor: user, router: @router)
      |> assert_has_error(%{"code" => "not_found"})
    end
  end
end
