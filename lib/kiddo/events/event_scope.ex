defmodule Kiddo.Events.EventScope do
  alias Kiddo.Accounts.User
  alias Kiddo.Events.Event

  def for_event(%Event{actor_id: nil}, context) do
    {:ok, scope(context, actor: nil, authorize?: false)}
  end

  def for_event(%Event{actor_id: actor_id}, context) do
    with {:ok, %User{} = actor} <-
           Ash.get(User, actor_id, scope: context, authorize?: false) do
      {:ok, scope(context, actor: actor, authorize?: true)}
    end
  end

  defp scope(context, overrides) do
    context
    |> Ash.Scope.to_opts(overrides)
    |> Map.new()
  end
end
