defmodule Kiddo.Events.EventDispatcher do
  alias Kiddo.Events.Event

  def dispatch(%Event{type: "activity.created"} = event) do
    Kiddo.Events.Handlers.ActivityCreated.handle(event)
  end

  def dispatch(%Event{type: "friend_request.created"} = event) do
    Kiddo.Events.Handlers.FriendRequestCreated.handle(event)
  end

  def dispatch(%Event{type: "friend_request.accepted"} = event) do
    Kiddo.Events.Handlers.FriendRequestAccepted.handle(event)
  end

  def dispatch(%Event{type: type}) do
    {:error, {:unknown_event_type, type}}
  end
end
