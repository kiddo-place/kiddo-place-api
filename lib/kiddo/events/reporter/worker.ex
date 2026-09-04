defmodule Kiddo.Events.Reporter.Worker do
  use Oban.Worker,
    queue: :discord,
    max_attempts: 3,
    unique: [
      period: :infinity,
      keys: [:event_id],
      states: :all
    ]

  alias Kiddo.Events.Event

  @impl true
  def perform(%Oban.Job{args: %{"event_id" => event_id}}) do
    with {:ok, event} <- Ash.get(Event, event_id, authorize?: false) do
      Kiddo.Events.Reporter.Discord.send_event(event)
    end
  end
end
