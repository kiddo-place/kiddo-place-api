defmodule KiddoWeb.Api.UserApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Accounts.{Profile, User}
  alias Kiddo.Social.FriendCode

  @router KiddoWeb.AshJsonApiRouter

  describe "GET /users/me" do
    test "returns the authenticated user and a null profile when no profile exists" do
      user = create_user()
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
      user = create_user()
      profile = create_profile(user, %{display_name: "Batman", locale: "en", kids: []})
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
      user = create_user()
      create_profile(user, %{display_name: "Batman", locale: "en", kids: []})
      friend_code = Ash.get!(FriendCode, %{owner_id: user.id}, authorize?: false)
      friend_code_id = friend_code.id

      Kiddo.Accounts
      |> get("/users/me", status: 200, actor: user, router: @router)
      |> assert_data_matches(%{
        "relationships" => %{
          "friend_code" => %{"data" => %{"id" => ^friend_code_id, "type" => "friend_code"}}
        }
      })
    end

    test "includes locale for the authenticated user's profile" do
      user = create_user()
      profile = create_profile(user, %{display_name: "Batman", locale: "de", kids: []})
      profile_id = profile.id

      Kiddo.Accounts
      |> get("/users/me?include=profile", status: 200, actor: user, router: @router)
      |> assert_has_matching_include(fn
        %{
          "id" => ^profile_id,
          "type" => "profile",
          "attributes" => %{"locale" => "de"}
        } ->
          true

        _ ->
          false
      end)
    end

    test "requires authentication" do
      Kiddo.Accounts
      |> get("/users/me", status: 403, router: @router)
      |> assert_has_error(%{"code" => "forbidden"})
    end
  end

  defp create_user do
    Ash.create!(User, %{},
      action: :create,
      domain: Kiddo.Accounts,
      context: %{private: %{ash_authentication?: true}}
    )
  end

  defp create_profile(user, %{} = attrs) do
    inviter = create_user()
    generate(profile(inviter))
    invite_code = generate(friend_code(inviter, code: "INV-#{String.upcase(inviter.id)}"))

    Ash.create!(
      Profile,
      Map.put(attrs, :invite_code, invite_code.code),
      action: :create,
      actor: user,
      domain: Kiddo.Accounts
    )
  end
end
