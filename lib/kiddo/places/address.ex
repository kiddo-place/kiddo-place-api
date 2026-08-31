defmodule Kiddo.Places.Address do
  # This could simply be an Ash.TypedStruct instead of embedded resource
  # (and the docs for embedded resources specifically mention addresses as examples)
  # but the embedded esource has support in Ash Admin. TypedStructs in AshAdmin
  # just cause it to crash.

  # allows the store the struct as a json map in events
  @derive {
    Jason.Encoder,
    only: [:street, :street_number, :postal_code, :city, :region, :country]
  }

  use Ash.Resource,
    data_layer: :embedded,
    embed_nil_values?: false

  attributes do
    attribute :street, :string do
      public? true
      constraints max_length: 240
    end

    attribute :street_number, :string do
      public? true
      constraints max_length: 40
    end

    attribute :postal_code, :string do
      public? true
      constraints max_length: 40
    end

    attribute :city, :string do
      public? true
      constraints max_length: 120
    end

    attribute :region, :string do
      public? true
      constraints max_length: 120
    end

    attribute :country, :string do
      public? true
      constraints max_length: 120
    end
  end
end
