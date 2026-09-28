defmodule Kiddo.Events.EventDispatcher do
  alias Kiddo.Events.{Event, EventScope}
  alias Kiddo.Notifications

  def dispatch(%Event{} = event), do: dispatch(event, %{})

  def dispatch(%Event{} = event, context) do
    with {:ok, scope} <- EventScope.for_event(event, context) do
      dispatch_with_scope(event, scope)
    end
  end

  def dispatch_with_scope(%Event{type: "profile.created"} = event, _scope) do
    with :ok <- Kiddo.Events.Reporter.report(event) do
      :ok
    end
  end

  def dispatch_with_scope(%Event{type: "activity.created"} = event, scope) do
    with :ok <- Notifications.Types.ActivityCreated.create_all_for_event(event, scope),
         :ok <- Kiddo.Events.Reporter.report(event) do
      :ok
    end
  end

  def dispatch_with_scope(%Event{type: "friend_request.created"} = event, scope) do
    with :ok <- Notifications.Types.FriendRequestCreated.create_all_for_event(event, scope),
         :ok <- Kiddo.Events.Reporter.report(event) do
      :ok
    end
  end

  def dispatch_with_scope(%Event{type: "friend_request.accepted"} = event, scope) do
    with :ok <- Notifications.Types.FriendRequestAccepted.create_all_for_event(event, scope),
         :ok <- Kiddo.Events.Reporter.report(event) do
      :ok
    end
  end

  def dispatch_with_scope(%Event{} = _event, _scope) do
    # any event without handlers
    :ok
  end
end
