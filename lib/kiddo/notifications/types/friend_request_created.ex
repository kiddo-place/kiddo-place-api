defmodule Kiddo.Notifications.Types.FriendRequestCreated do
  use Gettext, backend: Kiddo.Gettext

  alias Kiddo.Social.FriendRequest

  def prepare(event, user, friend_request) do
    Kiddo.Gettext.with_user_locale(user, fn ->
      %{
        title: title(friend_request),
        body: body(friend_request),
        category: :friend_request,
        channel: :friend_request,
        payload: %{},
        link: "/friend_request/#{friend_request.id}",
        dedupe_key: "#{event.dedupe_key}:#{user.id}",
        recipient_id: user.id,
        event_id: event.id
      }
    end)
  end

  defp title(_friend_request) do
    dgettext("notifications", "New friend request")
  end

  defp body(friend_request) do
    dgettext("notifications", "%{user_name} sent you a friend request.",
      user_name: friend_request.sender.profile.display_name
    )
  end

  def create_all_for_event(event, scope) do
    with {:ok, friend_request} <-
           Ash.get(
             FriendRequest,
             event.aggregate_id,
             load: [:recipient, sender: [:profile]],
             scope: scope,
             authorize?: false
           ) do
      notifications_attributes = [prepare(event, friend_request.recipient, friend_request)]

      Kiddo.Notifications.create_many(notifications_attributes, scope)
    end
  end
end
