defmodule Kiddo.Places.PlaceSnapshot do
  @moduledoc """
  A snapshot of a place. Places can change (or get deleted), but that
  shouldn't necessarily mean they're also deleted or changed in the activity.
  This preserves the original history.
  """

  # allows the store the struct as a json map in events
  @derive {
    Jason.Encoder,
    only: [:id, :name, :address, :latitude, :longitude, :source, :attribution]
  }

  use Ash.Resource,
    data_layer: :embedded,
    embed_nil_values?: false

  alias Kiddo.Places.Address

  attributes do
    attribute :id, :uuid do
      allow_nil? false
      public? true
    end

    attribute :name, :string do
      allow_nil? false
      public? true
    end

    attribute :address, Address do
      allow_nil? false
      public? true
    end

    attribute :latitude, :float do
      allow_nil? false
      public? true
      constraints min: -90, max: 90
    end

    attribute :longitude, :float do
      allow_nil? false
      public? true
      constraints min: -180, max: 180
    end

    attribute :source, :atom do
      allow_nil? true
      public? true
      constraints one_of: [:user, :data_source]
    end

    attribute :attribution, :string do
      allow_nil? true
      public? true
    end
  end
end
