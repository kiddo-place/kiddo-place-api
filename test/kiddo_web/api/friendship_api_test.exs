defmodule KiddoWeb.Api.FriendshipApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Social.Friendship

  @router KiddoWeb.AshJsonApiRouter

  describe "GET /friendships" do
    test "returns friendships for the authenticated user" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      friendship = generate(friendship(requester, recipient))
      friendship_id = friendship.id
      requester_id = requester.id
      recipient_id = recipient.id

      Kiddo.Social
      |> get("/friendships", status: 200, actor: requester, router: @router)
      |> assert_data_matches([
        %{
          "id" => ^friendship_id,
          "type" => "friendship",
          "attributes" => %{
            "requester_id" => ^requester_id,
            "recipient_id" => ^recipient_id
          }
        }
      ])
    end
  end

  describe "GET /friendships/:id" do
    test "returns a friendship to a participant" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      friendship = generate(friendship(requester, recipient))
      friendship_id = friendship.id

      Kiddo.Social
      |> get("/friendships/#{friendship.id}", status: 200, actor: recipient, router: @router)
      |> assert_data_matches(%{"id" => ^friendship_id, "type" => "friendship"})
    end

    test "includes both participant's public profiles" do
      requester = generate(user())
      recipient = generate(user())
      friendship = generate(friendship(requester, recipient))

      requester_profile =
        generate(profile(requester, display_name: "Requester", locale: "de"))

      recipient_profile =
        generate(profile(recipient, display_name: "Recipient", locale: "en"))

      requester_profile_id = requester_profile.id
      recipient_profile_id = recipient_profile.id

      Kiddo.Social
      |> get(
        "/friendships/#{friendship.id}?include=requester_profile,recipient_profile",
        status: 200,
        actor: requester,
        router: @router
      )
      |> assert_has_matching_include(fn
        %{
          "id" => ^requester_profile_id,
          "type" => "profile",
          "attributes" => attributes
        } ->
          attributes["display_name"] == "Requester" and
            attributes["locale"] == nil

        %{
          "id" => ^recipient_profile_id,
          "type" => "profile",
          "attributes" => attributes
        } ->
          attributes["display_name"] == "Recipient" and
            attributes["locale"] == nil

        _ ->
          false
      end)
      |> assert_has_matching_include(fn
        %{"id" => ^recipient_profile_id, "type" => "profile"} -> true
        _ -> false
      end)
    end
  end

  describe "DELETE /friendships/:id" do
    test "removes a friendship for a participant" do
      requester = generate(user())
      generate(profile(requester))
      recipient = generate(user())
      generate(profile(recipient))
      friendship = generate(friendship(requester, recipient))

      Kiddo.Social
      |> delete(
        "/friendships/#{friendship.id}",
        status: 200,
        actor: requester,
        router: @router
      )

      assert {:ok, nil} =
               Ash.get(Friendship, friendship.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end
  end
end
