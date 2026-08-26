defmodule KiddoWeb.Api.UserApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test

  alias Kiddo.Accounts.{Profile, User}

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
        "relationships" => %{"profile" => %{"data" => nil}}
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
    Ash.create!(
      Profile,
      attrs,
      action: :create,
      actor: user,
      domain: Kiddo.Accounts
    )
  end
end
