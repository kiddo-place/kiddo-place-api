defmodule KiddoWeb.Api.UserApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Accounts.User

  @router KiddoWeb.AshJsonApiRouter

  describe "GET /users/me" do
    test "returns the authenticated user and a null profile when no profile exists" do
      user = generate(user(locale: "en"))
      user_id = user.id

      Kiddo.Accounts
      |> get("/users/me", status: 200, actor: user, router: @router)
      |> assert_data_matches(%{
        "id" => ^user_id,
        "type" => "user",
        "relationships" => %{
          "profile" => %{"data" => nil},
          "friend_code" => %{"data" => nil}
        }
      })
    end

    test "returns the authenticated user's profile by default" do
      user = generate(user())
      profile = generate(profile(user, display_name: "Batman", kids: []))
      profile_id = profile.id

      Kiddo.Accounts
      |> get("/users/me", status: 200, actor: user, router: @router)
      |> assert_data_matches(%{
        "relationships" => %{
          "profile" => %{"data" => %{"id" => ^profile_id, "type" => "profile"}}
        }
      })
    end

    test "returns the authenticated user's friend code by default" do
      user = generate(user())
      generate(profile(user, display_name: "Batman", kids: []))
      friend_code = generate(friend_code(user, code: "FOOBAR"))
      friend_code_id = friend_code.id

      Kiddo.Accounts
      |> get("/users/me", status: 200, actor: user, router: @router)
      |> assert_data_matches(%{
        "relationships" => %{
          "friend_code" => %{"data" => %{"id" => ^friend_code_id, "type" => "friend_code"}}
        }
      })
    end

    test "requires authentication" do
      Kiddo.Accounts
      |> get("/users/me", status: 403, router: @router)
      |> assert_has_error(%{"code" => "forbidden"})
    end
  end

  describe "GET /users/:id" do
    test "cannot get another user" do
      user = generate(user())
      _user_profile = generate(profile(user))
      other_user = generate(user())

      Kiddo.Accounts
      |> get(
        "/users/#{other_user.id}",
        status: 404,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{"code" => "no_route_found"})
    end
  end

  describe "PATCH /users/me" do
    test "updates the authenticated user" do
      user = generate(user())
      user_id = user.id

      Kiddo.Accounts
      |> patch(
        "/users/me",
        %{
          "data" => %{
            "type" => "user",
            "id" => user.id,
            "attributes" => %{"locale" => "de"}
          }
        },
        status: 200,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "id" => ^user_id,
        "attributes" => %{"locale" => "de"}
      })
    end

    test "cannot update another user" do
      user = generate(user())
      user_id = user.id
      _user_profile = generate(profile(user))
      other_user = generate(user())

      Kiddo.Accounts
      |> patch(
        "/users/me",
        %{
          "data" => %{
            "type" => "user",
            # supply another user id
            "id" => other_user.id,
            "attributes" => %{"locale" => "de"}
          }
        },
        status: 200,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        # it still updates the current user
        "id" => ^user_id,
        "attributes" => %{"locale" => "de"}
      })
    end
  end

  describe "PATCH /users/:id" do
    test "cannot update another user" do
      user = generate(user())
      _user_profile = generate(profile(user))
      other_user = generate(user())

      Kiddo.Accounts
      |> patch(
        "/users/#{other_user.id}",
        %{
          "data" => %{
            "type" => "user",
            "id" => other_user.id,
            "attributes" => %{"locale" => "de"}
          }
        },
        status: 404,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{"code" => "no_route_found"})
    end
  end

  describe "DELETE /users/me" do
    test "deletes the authenticated user" do
      user = generate(user())
      user_id = user.id

      Kiddo.Accounts
      |> delete("/users/me", status: 200, actor: user, router: @router)

      assert {:ok, nil} = Ash.get(User, user_id, authorize?: false, not_found_error?: false)
    end

    test "requires authentication" do
      Kiddo.Accounts
      |> delete("/users/me", status: 403, router: @router)
      |> assert_has_error(%{"code" => "forbidden"})
    end
  end
end
