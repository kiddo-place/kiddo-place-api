defmodule Kiddo.Notifications.Types.FriendRequestCreatedTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Social.FriendRequest
  alias Kiddo.Notifications.Types.FriendRequestCreated

  import Kiddo.Generator

  describe "prepare" do
    test "contains all attributes" do
      sender = generate(user())
      generate(profile(sender, display_name: "Tim"))
      recipient = generate(user())
      generate(profile(recipient, display_name: "Struppi"))
      request = generate(friend_request(sender, recipient))

      activity =
        Ash.reload!(request, load: [:recipient, sender: [:profile]], authorize?: false)

      event =
        generate(
          event(
            type: "friend_request.created",
            aggregate_id: request.id,
            dedupe_key: FriendRequest.created_event_dedupe_key(activity),
            payload: FriendRequest.event_payload(activity),
            actor_id: sender.id
          )
        )

      attributes = FriendRequestCreated.prepare(event, recipient, activity)

      assert attributes.title == "New friend request"
      assert attributes.body == "Tim sent you a friend request."
      assert attributes.category == :friend_request
      assert attributes.channel == :friend_request
      assert attributes.payload == %{}
      assert attributes.link == "/friend_request/#{request.id}"
      assert attributes.dedupe_key == "#{event.dedupe_key}:#{recipient.id}"
      assert attributes.event_id == event.id
      assert attributes.recipient_id == recipient.id
    end

    test "supports de locale" do
      sender = generate(user())
      generate(profile(sender, display_name: "Tim"))
      recipient = generate(user(locale: "de"))
      generate(profile(recipient, display_name: "Struppi"))
      request = generate(friend_request(sender, recipient))

      activity =
        Ash.reload!(request, load: [:recipient, sender: [:profile]], authorize?: false)

      event =
        generate(
          event(
            type: "friend_request.created",
            aggregate_id: request.id,
            dedupe_key: FriendRequest.created_event_dedupe_key(activity),
            payload: FriendRequest.event_payload(activity),
            actor_id: sender.id
          )
        )

      attributes = FriendRequestCreated.prepare(event, recipient, activity)

      assert attributes.title == "Neue Freundschaftsanfrage"
      assert attributes.body == "Tim hat dir eine Freundschaftsanfrage gesendet."
    end
  end
end
