defmodule Kiddo.Events.Handlers.ActivityCreated do
  use Gettext, backend: Kiddo.Gettext

  alias Kiddo.Events.Event
  alias Kiddo.Notifications.Notification
  alias Kiddo.Social.Friendship

  require Ash.Query
  import Ash.Expr

  def handle(%Event{} = event), do: handle(event, %{})

  def handle(%Event{} = event, context) do
    author_id = event.payload["author_id"]
    activity_id = event.payload["activity_id"]

    with author_id when is_binary(author_id) <- author_id,
         activity_id when is_binary(activity_id) <- activity_id,
         {:ok, friendships} <- friendships_for(author_id, context) do
      friendships
      |> Enum.map(&friend_id(&1, author_id))
      |> Enum.uniq()
      |> Enum.reduce_while(:ok, fn recipient_id, :ok ->
        create_notification(event, activity_id, recipient_id, context)
      end)
    else
      {:error, error} -> {:error, error}
      _invalid_payload -> {:error, {:invalid_event_payload, event.type}}
    end
  end

  defp friendships_for(author_id, context) do
    Friendship
    |> Ash.Query.filter(expr(requester_id == ^author_id or recipient_id == ^author_id))
    |> Ash.read(authorize?: false, scope: context)
  end

  defp friend_id(%Friendship{requester_id: author_id, recipient_id: recipient_id}, author_id),
    do: recipient_id

  defp friend_id(%Friendship{requester_id: recipient_id}, _author_id), do: recipient_id

  defp create_notification(event, activity_id, recipient_id, context) do
    attributes =
      Kiddo.Gettext.with_user_locale_by_id(recipient_id, fn ->
        %{
          title: dgettext("notifications", "New activity"),
          body: dgettext("notifications", "A friend shared a new activity."),
          category: :activity_created,
          channel: "friend_activity",
          payload: event.payload,
          link: "/activities/#{activity_id}",
          dedupe_key: "#{event.dedupe_key}:#{recipient_id}",
          recipient_id: recipient_id,
          event_id: event.id
        }
      end)

    case Ash.create(Notification, attributes, action: :create, scope: context) do
      {:ok, _notification} -> {:cont, :ok}
      {:error, error} -> {:halt, {:error, error}}
    end
  end
end
