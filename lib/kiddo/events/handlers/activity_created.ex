defmodule Kiddo.Events.Handlers.ActivityCreated do
  alias Kiddo.Events.Event

  def handle(%Event{} = event) do
    IO.inspect(event)
  end
end
