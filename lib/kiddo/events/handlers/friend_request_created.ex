defmodule Kiddo.Events.Handlers.FriendRequestCreated do
  use Gettext, backend: Kiddo.Gettext

  alias Kiddo.Events.Event
  alias Kiddo.Notifications.Notification

  def handle(%Event{} = event), do: handle(event, %{})

  def handle(%Event{} = event, context) do
    create_notification(
      event,
      event.payload["recipient_id"],
      event.payload["friend_request_id"],
      context
    )
  end

  defp create_notification(%Event{} = event, recipient_id, friend_request_id, context)
       when is_binary(recipient_id) and is_binary(friend_request_id) do
    attributes =
      Kiddo.Gettext.with_user_locale_by_id(recipient_id, fn ->
        %{
          title: dgettext("notifications", "New friend request"),
          body: dgettext("notifications", "You have a new friend request."),
          category: :friend_request,
          channel: "friend_request",
          payload: event.payload,
          link: "/friend_requests/#{friend_request_id}",
          dedupe_key: event.dedupe_key,
          recipient_id: recipient_id,
          event_id: event.id
        }
      end)

    case Ash.create(
           Notification,
           attributes,
           action: :create,
           scope: context
         ) do
      {:ok, _notification} -> :ok
      {:error, error} -> {:error, error}
    end
  end

  defp create_notification(%Event{type: type}, _recipient_id, _friend_request_id, _context),
    do: {:error, {:invalid_event_payload, type}}
end
