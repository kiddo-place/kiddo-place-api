defmodule Kiddo.Events.Changes.RecordEvent do
  use Ash.Resource.Change

  alias Ash.Changeset
  alias Kiddo.Events

  @impl true
  def change(changeset, opts, context) do
    type = Keyword.fetch!(opts, :type)
    dedupe_key = Keyword.fetch!(opts, :dedupe_key)
    payload = Keyword.fetch!(opts, :payload)

    Changeset.after_action(changeset, fn _changeset, record ->
      attributes = %{
        type: type,
        aggregate_id: record.id,
        dedupe_key: dedupe_key.(record),
        actor_id: actor_id(context),
        payload: payload.(record)
      }

      case Events.create_event(attributes, scope: context) do
        {:ok, _event} ->
          {:ok, record}

        {:error, error} ->
          {:error, error}
      end
    end)
  end

  defp actor_id(%{actor: %{id: id}}), do: id
  defp actor_id(_context), do: nil
end
