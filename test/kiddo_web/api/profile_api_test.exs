defmodule KiddoWeb.Api.ProfileApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Accounts.{Profile, User}
  alias Kiddo.Social.FriendRequest

  @router KiddoWeb.AshJsonApiRouter

  describe "POST /profiles" do
    test "creates the authenticated user's profile" do
      user = create_user()
      inviter = create_user()
      generate(profile(inviter))
      invite_code = generate(friend_code(inviter))
      inviter_id = inviter.id

      Kiddo.Accounts
      |> post(
        "/profiles",
        %{
          "data" => %{
            "type" => "profile",
            "attributes" => %{
              "display_name" => "Batman",
              "locale" => "en",
              "kids" => ["Robin"],
              "invite_code" => invite_code.code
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

      assert {:ok, [friend_request]} = Ash.read(FriendRequest, authorize?: false)
      assert friend_request.sender_id == user.id
      assert friend_request.recipient_id == inviter_id
      assert friend_request.status == :pending
    end

    test "requires an invite code" do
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
              "kids" => []
            }
          }
        },
        status: 400,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{"code" => "required"})
    end

    test "allows the static invite code" do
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
              "kids" => [],
              "invite_code" => "HEYKIDDO"
            }
          }
        },
        status: 201,
        actor: user,
        router: @router
      )
      |> assert_data_matches(%{"type" => "profile"})
    end

    test "limits profile creation attempts per actor" do
      user = create_user()

      responses =
        for _attempt <- 1..11 do
          Kiddo.Accounts
          |> post(
            "/profiles",
            %{
              "data" => %{
                "type" => "profile",
                "attributes" => %{
                  "display_name" => "Batman",
                  "locale" => "en",
                  "kids" => [],
                  "invite_code" => "HEYKIDDO"
                }
              }
            },
            actor: user,
            router: @router
          )
        end

      assert hd(responses).status == 201
      assert List.last(responses).status == 429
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
    inviter = create_user()
    generate(profile(inviter))
    invite_code = generate(friend_code(inviter, code: "INV-#{String.upcase(inviter.id)}"))

    Ash.create!(
      Profile,
      %{display_name: "Batman", locale: "en", kids: [], invite_code: invite_code.code},
      action: :create,
      actor: user,
      domain: Kiddo.Accounts
    )
  end
end
