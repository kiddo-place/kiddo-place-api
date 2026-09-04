defmodule Kiddo.Events.Reporter do
  alias Kiddo.Events.Event

  def report(%Event{} = event) do
    with {:ok, _job} <- enqueue(event.id) do
      :ok
    end
  end

  def enqueue(event_id) do
    %{event_id: event_id}
    |> Kiddo.Events.Reporter.Worker.new()
    |> Oban.insert()
  end
end
