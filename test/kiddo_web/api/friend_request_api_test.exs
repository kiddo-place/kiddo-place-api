defmodule KiddoWeb.Api.FriendRequestApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Social.Friendship

  @router KiddoWeb.AshJsonApiRouter

  describe "POST /friend_requests" do
    test "creates a request using the recipient's friend code" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      friend_code = generate(friend_code(recipient, code: "ABCD23"))
      sender_id = sender.id
      recipient_id = recipient.id

      Kiddo.Social
      |> post(
        "/friend_requests",
        %{
          "data" => %{
            "type" => "friend_request",
            "attributes" => %{"friend_code" => friend_code.code}
          }
        },
        status: 201,
        actor: sender,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "friend_request",
        "attributes" => %{
          "sender_id" => ^sender_id,
          "recipient_id" => ^recipient_id,
          "status" => "pending",
          "responded_at" => nil
        }
      })
    end
  end

  describe "GET /friend_requests" do
    test "returns only requests involving the authenticated user" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      other_recipient = generate(user())
      generate(profile(other_recipient))
      request = generate(friend_request(sender, recipient))
      _other_request = generate(friend_request(sender, other_recipient))
      request_id = request.id
      sender_id = sender.id
      recipient_id = recipient.id

      Kiddo.Social
      |> get("/friend_requests", status: 200, actor: recipient, router: @router)
      |> assert_data_matches([
        %{
          "id" => ^request_id,
          "type" => "friend_request",
          "attributes" => %{
            "sender_id" => ^sender_id,
            "recipient_id" => ^recipient_id,
            "status" => "pending"
          }
        }
      ])
    end

    test "filters by status and recipient direction" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      other_recipient = generate(user())
      generate(profile(other_recipient))
      pending_request = generate(friend_request(sender, recipient))
      ignored_request = generate(friend_request(other_recipient, recipient))
      _other_pending_request = generate(friend_request(sender, other_recipient))

      assert {:ok, _ignored_request} =
               Ash.update(ignored_request, %{}, action: :ignore, actor: recipient)

      request_id = pending_request.id

      Kiddo.Social
      |> get(
        "/friend_requests?filter[status]=pending&filter[recipient_id]=#{recipient.id}",
        status: 200,
        actor: recipient,
        router: @router
      )
      |> assert_data_matches([
        %{"id" => ^request_id, "type" => "friend_request"}
      ])
    end
  end

  describe "GET /friend_requests/:id" do
    test "returns a request to a participant" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))
      request_id = request.id

      Kiddo.Social
      |> get("/friend_requests/#{request.id}", status: 200, actor: recipient, router: @router)
      |> assert_data_matches(%{"id" => ^request_id, "type" => "friend_request"})
    end

    test "includes the sender's public profile" do
      sender = generate(user())
      sender_profile = generate(profile(sender, display_name: "Sender", locale: "de"))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))
      sender_profile_id = sender_profile.id

      Kiddo.Social
      |> get(
        "/friend_requests/#{request.id}?include=sender_profile",
        status: 200,
        actor: recipient,
        router: @router
      )
      |> assert_has_matching_include(fn
        %{
          "id" => ^sender_profile_id,
          "type" => "profile",
          "attributes" => attributes
        } ->
          attributes["display_name"] == "Sender" and
            attributes["locale"] == nil and
            attributes["kids"] == []

        _ ->
          false
      end)
    end
  end

  describe "PATCH /friend_requests/:id/accept" do
    test "accepts a request and creates a friendship" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))
      request_id = request.id

      Kiddo.Social
      |> patch(
        "/friend_requests/#{request.id}/accept",
        %{"data" => %{"type" => "friend_request", "id" => request.id}},
        status: 200,
        actor: recipient,
        router: @router
      )
      |> assert_data_matches(%{
        "id" => ^request_id,
        "attributes" => %{
          "status" => "accepted",
          "friendship_id" => friendship_id
        }
      })

      assert {:ok, [friendship]} = Ash.read(Friendship, authorize?: false)
      assert friendship_id == friendship.id
    end
  end

  describe "PATCH /friend_requests/:id/ignore" do
    test "ignores a request without creating a friendship" do
      sender = generate(user())
      generate(profile(sender))
      recipient = generate(user())
      generate(profile(recipient))
      request = generate(friend_request(sender, recipient))

      Kiddo.Social
      |> patch(
        "/friend_requests/#{request.id}/ignore",
        %{"data" => %{"type" => "friend_request", "id" => request.id}},
        status: 200,
        actor: recipient,
        router: @router
      )
      |> assert_data_matches(%{"attributes" => %{"status" => "ignored"}})

      assert {:ok, []} = Ash.read(Friendship, authorize?: false)
    end
  end
end
