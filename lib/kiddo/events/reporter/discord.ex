defmodule Kiddo.Events.Reporter.Discord do
  alias Kiddo.Events.Event

  require Logger

  @admin_base_url "https://api.kiddo.place/ops/admin"

  def send_event(%Event{} = event) do
    config = config()

    if config.webhook_url != nil do
      send_request(event)
    else
      Logger.info("Discord Feed disabled. Did not sent message:", payload_from_event(event))
      :ok
    end
  end

  defp config do
    config = Application.get_env(:kiddo, :discord_feed, []) |> Map.new()

    %{
      webhook_url: Map.get(config, :webhook_url),
      req_options: Map.get(config, :req_options, [])
    }
  end

  defp send_request(event) do
    config = config()
    body = payload_from_event(event)

    request_options = config.req_options |> Keyword.merge(url: config.webhook_url, json: body)

    case Req.post(request_options) do
      {:ok, %{status: status, body: _body}} when status in 200..299 -> :ok
      {:ok, %{status: status, body: body}} -> {:error, {:discord_http_error, status, body}}
      {:error, reason} -> {:error, {:discord_request_failed, reason}}
    end
  end

  defp payload_from_event(event) do
    %{
      embeds: [
        %{
          title: message_title(event),
          fields: message_fields(event)
        }
      ]
    }
  end

  defp message_title(%Event{type: "profile.created"}), do: "A new user onboarded"
  defp message_title(%Event{type: "activity.created"}), do: "A user created a new activity"
  defp message_title(%Event{type: "friend_request.created"}), do: "A friend request was sent"
  defp message_title(%Event{type: "friend_request.accepted"}), do: "A friend request was accepted"
  defp message_title(%Event{} = event), do: event.type

  defp message_fields(%Event{type: "profile.created"} = event),
    do: [
      %{
        name: "Profile",
        value: view_profile_link(event.payload["profile_id"]),
        inline: true
      },
      %{
        name: "User",
        value: view_user_link(event.actor_id),
        inline: true
      },
      %{
        name: "Created at",
        value: event.payload["created_at"]
      }
    ]

  defp message_fields(%Event{type: "activity.created"} = event),
    do: [
      %{
        name: "Activity",
        value: view_activity_link(event.aggregate_id),
        inline: true
      },
      %{
        name: "User",
        value: view_user_link(event.actor_id),
        inline: true
      },
      %{
        name: "Place",
        value: view_place_link(event.payload["place_id"]),
        inline: true
      },
      %{
        name: "Place Name",
        value: event.payload["place_snapshot"]["name"],
        inline: true
      },
      %{
        name: "Created at",
        value: event.payload["created_at"]
      }
    ]

  defp message_fields(%Event{type: "friend_request.created"} = event),
    do: [
      %{
        name: "Friend Request",
        value: view_friend_request_link(event.aggregate_id)
      },
      %{
        name: "From",
        value: view_user_link(event.payload["sender_id"]),
        inline: true
      },
      %{
        name: "To",
        value: view_user_link(event.payload["recipient_id"]),
        inline: true
      },
      %{
        name: "Created at",
        value: event.payload["created_at"]
      }
    ]

  defp message_fields(%Event{type: "friend_request.accepted"} = event),
    do: [
      %{
        name: "Friend Request",
        value: view_friend_request_link(event.aggregate_id)
      },
      %{
        name: "From",
        value: view_user_link(event.payload["sender_id"]),
        inline: true
      },
      %{
        name: "To",
        value: view_user_link(event.payload["recipient_id"]),
        inline: true
      },
      %{
        name: "Accepted at",
        value: event.payload["responded_at"]
      }
    ]

  defp message_fields(%Event{} = event),
    do: [
      %{
        name: "Event",
        value: view_event_link(event.id)
      },
      %{
        name: "Event created at",
        value: event.created_at
      }
    ]

  defp view_user_link(user_id) when is_binary(user_id) do
    "[#{user_id}](#{@admin_base_url}?domain=Accounts&resource=User&table=&primary_key=#{user_id}&action_type=read)"
  end

  defp view_user_link(_), do: "-"

  defp view_profile_link(profile_id) when is_binary(profile_id) do
    "[#{profile_id}](#{@admin_base_url}?domain=Accounts&resource=Profile&table=&primary_key=#{profile_id}&action_type=read)"
  end

  defp view_profile_link(_), do: "-"

  defp view_activity_link(activity_id) when is_binary(activity_id) do
    "[#{activity_id}](#{@admin_base_url}?domain=Social&resource=Activity&table=&primary_key=#{activity_id}&action_type=read)"
  end

  defp view_activity_link(_), do: "-"

  defp view_place_link(place_id) when is_binary(place_id) do
    "[#{place_id}](#{@admin_base_url}?domain=Places&resource=Place&table=&primary_key=#{place_id}&action_type=read)"
  end

  defp view_place_link(_), do: "-"

  defp view_friend_request_link(friend_request_id) when is_binary(friend_request_id) do
    "[#{friend_request_id}](#{@admin_base_url}?domain=Social&resource=FriendRequest&table=&primary_key=#{friend_request_id}&action_type=read)"
  end

  defp view_friend_request_link(_), do: "-"

  defp view_event_link(event_id) when is_binary(event_id) do
    "[#{event_id}](#{@admin_base_url}?domain=Events&resource=Event&table=&primary_key=#{event_id}&action_type=read)"
  end

  defp view_event_link(_), do: "-"
end
