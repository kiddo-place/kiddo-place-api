defmodule Kiddo.Events.EventDispatcher do
  alias Kiddo.Events.Event

  def dispatch(%Event{} = event), do: dispatch(event, %{})

  def dispatch(%Event{type: "activity.created"} = event, context) do
    Kiddo.Events.Handlers.ActivityCreated.handle(event, context)
  end

  def dispatch(%Event{type: "friend_request.created"} = event, context) do
    Kiddo.Events.Handlers.FriendRequestCreated.handle(event, context)
  end

  def dispatch(%Event{type: "friend_request.accepted"} = event, context) do
    Kiddo.Events.Handlers.FriendRequestAccepted.handle(event, context)
  end

  def dispatch(%Event{type: type}, _context) do
    {:error, {:unknown_event_type, type}}
  end
end
