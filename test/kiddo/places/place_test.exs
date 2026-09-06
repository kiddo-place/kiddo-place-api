defmodule Kiddo.Places.PlaceTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Places.{Address, Place}

  describe "create :create" do
    test "creates a place with a typed address" do
      assert {:ok, place} =
               Ash.create(
                 Place,
                 %{
                   name: "Trude-Herr-Park",
                   address: %{
                     street: "Zwirnerstraße",
                     street_number: "16",
                     postal_code: "50678",
                     city: "Köln",
                     country: "Germany"
                   },
                   latitude: 50.9251,
                   longitude: 6.9631
                 },
                 action: :create
               )

      assert place.name == "Trude-Herr-Park"
      assert %Address{} = place.address
      assert place.address.street == "Zwirnerstraße"
      assert place.latitude == 50.9251
      assert place.longitude == 6.9631
      assert place.status == :published
      assert place.source == nil
      assert place.author_id == nil
    end

    test "validates coordinate ranges" do
      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 Place,
                 %{
                   name: "Invalid place",
                   address: %{city: "Berlin"},
                   latitude: 91,
                   longitude: 13.4313
                 },
                 action: :create
               )
    end

    test "sets the author from the actor" do
      user = generate(user())

      assert {:ok, place} =
               Ash.create(
                 Place,
                 %{
                   name: "User place",
                   address: %{city: "Köln"},
                   latitude: 50.9251,
                   longitude: 6.9631
                 },
                 action: :create,
                 actor: user
               )

      assert place.author_id == user.id
    end
  end

  describe "read :nearby" do
    test "returns published places within the radius" do
      user = generate(user())
      generate(profile(user))
      nearby = generate(place(latitude: 50.9251, longitude: 6.9631))
      _far_away = generate(place(latitude: 51.0, longitude: 6.9631))
      _unlisted = generate(place(latitude: 50.9251, longitude: 6.9631, status: :unlisted))

      query =
        Ash.Query.for_read(Place, :nearby, %{
          latitude: 50.9251,
          longitude: 6.9631,
          radius_meters: 1_000
        })

      assert {:ok, places} = Ash.read(query, actor: user)

      assert length(places) == 1
      [first_place] = places
      assert first_place.id == nearby.id
    end

    test "uses the data source place visibility" do
      user = generate(user())
      generate(profile(user))
      data_source = generate(data_source(place_visibility: :all_unlisted))

      _hidden =
        generate(
          place(
            latitude: 50.9251,
            longitude: 6.9631,
            data_source_id: data_source.id,
            visibility: :public
          )
        )

      query =
        Ash.Query.for_read(Place, :nearby, %{
          latitude: 50.9251,
          longitude: 6.9631,
          radius_meters: 1_000
        })

      assert {:ok, []} = Ash.read(query, actor: user)
    end

    test "uses the place visibility for a default data source" do
      user = generate(user())
      generate(profile(user))
      data_source = generate(data_source(place_visibility: :default))

      visible =
        generate(
          place(
            latitude: 50.9251,
            longitude: 6.9631,
            data_source_id: data_source.id,
            visibility: :public
          )
        )

      _hidden =
        generate(
          place(
            latitude: 50.9251,
            longitude: 6.9631,
            data_source_id: data_source.id,
            visibility: :unlisted
          )
        )

      query =
        Ash.Query.for_read(Place, :nearby, %{
          latitude: 50.9251,
          longitude: 6.9631,
          radius_meters: 1_000
        })

      assert {:ok, [place]} = Ash.read(query, actor: user)
      assert place.id == visible.id
    end

    test "requires an actor with a profile" do
      user = generate(user())

      query =
        Ash.Query.for_read(Place, :nearby, %{
          latitude: 50.9251,
          longitude: 6.9631,
          radius_meters: 1_000
        })

      assert {:error, %Ash.Error.Forbidden{}} = Ash.read(query, actor: user)
    end
  end

  describe "calculations" do
    test "calculates visibility and attribution without a data source" do
      generate(place(visibility: :unlisted))

      assert {:ok, [place]} =
               Ash.read(Place, load: [:effective_visibility, :attribution], authorize?: false)

      assert place.effective_visibility == :unlisted
      assert place.attribution == nil
    end

    test "calculates visibility and attribution from a data source" do
      data_source = generate(data_source(place_visibility: :all_unlisted))
      generate(place(data_source_id: data_source.id, visibility: :public))

      assert {:ok, [place]} =
               Ash.read(Place, load: [:effective_visibility, :attribution], authorize?: false)

      assert place.effective_visibility == :unlisted
      assert place.attribution == "Test attribution"
    end
  end

  describe "update :update" do
    test "updates a place" do
      place = generate(place())

      assert {:ok, updated_place} =
               Ash.update(place, %{name: "Updated park"}, action: :update)

      assert updated_place.name == "Updated park"
    end
  end

  describe "destroy :destroy" do
    test "destroys a place" do
      place = generate(place())

      assert :ok = Ash.destroy(place, action: :destroy)

      assert {:ok, nil} =
               Ash.get(Place, place.id, authorize?: false, not_found_error?: false)
    end
  end
end
