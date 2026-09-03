defmodule Kiddo.Notifications.Types.ActivityCreated do
  use Gettext, backend: Kiddo.Gettext

  alias Kiddo.Social.Activity

  def prepare(event, user, activity) do
    Kiddo.Gettext.with_user_locale(user, fn ->
      %{
        title: title(activity),
        body: body(activity),
        category: :activity_created,
        channel: "friend_activity",
        payload: %{},
        link: "/activities/#{activity.id}",
        dedupe_key: "#{event.dedupe_key}:#{user.id}",
        recipient_id: user.id,
        event_id: event.id
      }
    end)
  end

  defp title(_activity) do
    dgettext("notifications", "A friend is active")
  end

  defp body(%{author: %{profile: %{kids: kids}}} = activity) when length(kids) > 0 do
    kids = Enum.join(kids, ", ")

    dgettext("notifications", "%{author_name} just checked in at %{place_name} with %{kids}.",
      author_name: activity.author.profile.display_name,
      place_name: activity.place.name,
      kids: kids
    )
  end

  defp body(activity) do
    dgettext("notifications", "%{author_name} just checked in at %{place_name}.",
      author_name: activity.author.profile.display_name,
      place_name: activity.place.name
    )
  end

  def create_all_for_event(event, scope) do
    with {:ok, activity} <-
           Ash.get(
             Activity,
             event.aggregate_id,
             load: [:place, author: [:friends, :profile]],
             scope: scope,
             authorize?: false
           ) do
      notifications_attributes =
        Enum.map(activity.author.friends, fn friend ->
          prepare(event, friend, activity)
        end)

      Kiddo.Notifications.create_many(notifications_attributes, scope)
    end
  end
end
