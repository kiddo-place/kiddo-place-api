defmodule Kiddo.Social.Changes.StorePlaceSnapshot do
  use Ash.Resource.Change

  alias Ash.Changeset
  alias Kiddo.Places.{Place, PlaceSnapshot}

  @impl true
  def change(changeset, _opts, context) do
    Changeset.before_action(changeset, fn changeset ->
      case resolve_place(changeset, context) do
        {:ok, place} ->
          changeset
          |> Changeset.force_change_attribute(:place_id, place.id)
          |> Changeset.force_change_attribute(:place_snapshot, snapshot(place))
          |> Changeset.manage_relationship(:place, place, type: :append_and_remove)

        {:error, error} ->
          Changeset.add_error(changeset, error)
      end
    end)
  end

  defp resolve_place(changeset, context) do
    case Changeset.fetch_argument(changeset, :place_id) do
      {:ok, place_id} when not is_nil(place_id) ->
        Ash.get(Place, place_id, scope: context, load: [:attribution])

      _ ->
        case Changeset.fetch_argument(changeset, :new_place) do
          {:ok, place} ->
            Ash.create(Place, place, action: :create, scope: context, load: [:attribution])

          :error ->
            {:error, "an existing place or a new place is required"}
        end
    end
  end

  defp snapshot(place) do
    %PlaceSnapshot{
      id: place.id,
      name: place.name,
      address: place.address,
      latitude: place.latitude,
      longitude: place.longitude,
      source: place.source,
      attribution: place.attribution
    }
  end
end
