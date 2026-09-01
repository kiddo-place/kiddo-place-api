defmodule Kiddo.Events.Handlers.FriendRequestAccepted do
  alias Kiddo.Events.Event
  alias Kiddo.Notifications.Notification

  def handle(%Event{} = event), do: handle(event, %{})

  def handle(%Event{} = event, context) do
    create_notification(
      event,
      event.payload["sender_id"],
      event.payload["friendship_id"],
      context
    )
  end

  defp create_notification(%Event{} = event, sender_id, friendship_id, context)
       when is_binary(sender_id) and is_binary(friendship_id) do
    Ash.create(
      Notification,
      %{
        title: "Friend request accepted",
        body: "Your friend request was accepted.",
        category: :friend_request,
        channel: "friend_request",
        payload: event.payload,
        link: "/friendships/#{friendship_id}",
        dedupe_key: event.dedupe_key,
        recipient_id: sender_id,
        event_id: event.id
      },
      action: :create,
      scope: context
    )
    |> case do
      {:ok, _notification} ->
        :ok

      {:error, error} ->
        {:error, error}
    end
  end

  defp create_notification(%Event{type: type}, _sender_id, _friendship_id, _context),
    do: {:error, {:invalid_event_payload, type}}
end
