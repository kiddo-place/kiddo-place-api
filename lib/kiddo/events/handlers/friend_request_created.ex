defmodule Kiddo.Events.Handlers.FriendRequestCreated do
  alias Kiddo.Events.Event

  def handle(%Event{} = event) do
    IO.inspect(event)
  end
end
