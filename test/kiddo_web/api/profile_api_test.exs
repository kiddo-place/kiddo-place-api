defmodule KiddoWeb.Api.ProfileApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Social.FriendRequest

  @router KiddoWeb.AshJsonApiRouter

  describe "POST /profiles" do
    test "creates the authenticated user's profile" do
      user = generate(user())
      inviter = generate(user())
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
        "attributes" => %{"display_name" => "Batman", "kids" => ["Robin"]}
      })

      assert {:ok, [friend_request]} = Ash.read(FriendRequest, authorize?: false)
      assert friend_request.sender_id == user.id
      assert friend_request.recipient_id == inviter_id
      assert friend_request.status == :pending
    end

    test "requires an invite code" do
      user = generate(user())

      Kiddo.Accounts
      |> post(
        "/profiles",
        %{
          "data" => %{
            "type" => "profile",
            "attributes" => %{
              "display_name" => "Batman",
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
      user = generate(user())

      Kiddo.Accounts
      |> post(
        "/profiles",
        %{
          "data" => %{
            "type" => "profile",
            "attributes" => %{
              "display_name" => "Batman",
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
      user = generate(user())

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
      user = generate(user())
      profile = generate(profile(user))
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
      user = generate(user())
      _user_profile = generate(profile(user))
      other_user = generate(user())
      other_profile = generate(profile(other_user))

      Kiddo.Accounts
      |> patch(
        "/profiles/#{other_profile.id}",
        %{
          "data" => %{
            "type" => "profile",
            "id" => other_profile.id,
            "attributes" => %{"display_name" => "Not Batman"}
          }
        },
        status: 403,
        actor: user,
        router: @router
      )
      |> assert_has_error(%{
        "code" => "forbidden"
      })
    end
  end
end
