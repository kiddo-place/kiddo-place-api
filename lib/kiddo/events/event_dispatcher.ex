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

  def dispatch(%Event{} = _event, _context) do
    # any event without handlers
    :ok
  end
end
