defmodule KiddoWeb.Api.ProfileApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test

  alias Kiddo.Accounts.{Profile, User}

  @router KiddoWeb.AshJsonApiRouter

  describe "POST /profiles" do
    test "creates the authenticated user's profile" do
      user = create_user()

      Kiddo.Accounts
      |> post(
        "/profiles",
        %{
          "data" => %{
            "type" => "profile",
            "attributes" => %{
              "display_name" => "Batman",
              "locale" => "en",
              "kids" => ["Robin"]
            }
          }
        },
        status: 201,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "profile",
        "attributes" => %{"display_name" => "Batman", "locale" => "en", "kids" => ["Robin"]}
      })
    end
  end

  describe "PATCH /profiles/:id" do
    test "updates the authenticated user's profile" do
      user = create_user()
      profile = create_profile(user)
      profile_id = profile.id

      Kiddo.Accounts
      |> patch(
        "/profiles/#{profile.id}",
        %{
          "data" => %{
            "type" => "profile",
            "id" => profile.id,
            "attributes" => %{"display_name" => "Batperson"}
          }
        },
        status: 200,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{
        "id" => ^profile_id,
        "attributes" => %{"display_name" => "Batperson"}
      })
    end

    test "does not update another user's profile" do
      user = create_user()
      _user_profile = create_profile(user)
      other_user = create_user()
      profile = create_profile(other_user)

      Kiddo.Accounts
      |> patch(
        "/profiles/#{profile.id}",
        %{
          "data" => %{
            "type" => "profile",
            "id" => profile.id,
            "attributes" => %{"display_name" => "Not Batman"}
          }
        },
        status: 404,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{
        "code" => "not_found"
      })
    end
  end

  defp create_user do
    Ash.create!(User, %{},
      action: :create,
      domain: Kiddo.Accounts,
      context: %{private: %{ash_authentication?: true}}
    )
  end

  defp create_profile(user) do
    Ash.create!(
      Profile,
      %{display_name: "Batman", locale: "en", kids: []},
      action: :create,
      actor: user,
      domain: Kiddo.Accounts
    )
  end
end
