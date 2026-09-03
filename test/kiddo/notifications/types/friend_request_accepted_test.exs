defmodule Kiddo.Notifications.Types.FriendRequestAcceptedTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Social.FriendRequest
  alias Kiddo.Notifications.Types.FriendRequestAccepted

  import Kiddo.Generator

  describe "prepare" do
    test "contains all attributes" do
      sender = generate(user())
      generate(profile(sender, display_name: "Tim"))
      recipient = generate(user())
      generate(profile(recipient, display_name: "Struppi"))
      request = generate(friend_request(sender, recipient))

      activity =
        Ash.reload!(request, load: [:sender, recipient: [:profile]], authorize?: false)

      event =
        generate(
          event(
            type: "friend_request.accepted",
            aggregate_id: request.id,
            dedupe_key: FriendRequest.accepted_event_dedupe_key(activity),
            payload: FriendRequest.event_payload(activity),
            actor_id: sender.id
          )
        )

      attributes = FriendRequestAccepted.prepare(event, sender, activity)

      assert attributes.title == "Friend request accepted"
      assert attributes.body == "Struppi accepted your friend request."
      assert attributes.category == :friend_request
      assert attributes.channel == :friend_request
      assert attributes.payload == %{}
      assert attributes.link == "/friend_request/#{request.id}"
      assert attributes.dedupe_key == "#{event.dedupe_key}:#{sender.id}"
      assert attributes.event_id == event.id
      assert attributes.recipient_id == sender.id
    end

    test "supports de locale" do
      sender = generate(user(locale: "de"))
      generate(profile(sender, display_name: "Tim"))
      recipient = generate(user())
      generate(profile(recipient, display_name: "Struppi"))
      request = generate(friend_request(sender, recipient))

      activity =
        Ash.reload!(request, load: [:sender, recipient: [:profile]], authorize?: false)

      event =
        generate(
          event(
            type: "friend_request.accepted",
            aggregate_id: request.id,
            dedupe_key: FriendRequest.accepted_event_dedupe_key(activity),
            payload: FriendRequest.event_payload(activity),
            actor_id: sender.id
          )
        )

      attributes = FriendRequestAccepted.prepare(event, sender, activity)

      assert attributes.title == "Freundschaftsanfrage angenommen"
      assert attributes.body == "Struppi hat deine Freundschaftsanfrage angenommen."
    end
  end
end
