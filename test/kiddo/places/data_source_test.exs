defmodule Kiddo.Places.DataSourceTest do
  use Kiddo.DataCase, async: false
  use AshOban.Test, repo: Kiddo.Repo

  import Kiddo.Generator

  alias Kiddo.Places.{DataSource, Place}

  setup do
    previous_config = Application.get_env(:kiddo, :places_data_source)

    Application.put_env(:kiddo, :places_data_source,
      github_token: "test-github-token",
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    on_exit(fn ->
      Application.put_env(:kiddo, :places_data_source, previous_config)
    end)

    :ok
  end

  describe "create :create" do
    test "starts pending and schedules processing" do
      assert {:ok, %DataSource{processing_status: :pending} = data_source} =
               Ash.create(
                 DataSource,
                 %{
                   name: "Playgrounds",
                   url:
                     "https://raw.githubusercontent.com/kiddo-place/data-sources/main/places.geojson",
                   place_visibility: :default
                 },
                 action: :create
               )

      assert data_source.place_visibility == :default
      assert_would_schedule(data_source, :process)
      assert_triggered(data_source, :process)
    end

    test "rejects URLs outside the Kiddo Place data-sources repository" do
      assert {:error, %Ash.Error.Invalid{}} =
               Ash.create(
                 DataSource,
                 %{
                   name: "Playgrounds",
                   url:
                     "https://raw.githubusercontent.com/example/data-source/main/places.geojson",
                   place_visibility: :default
                 },
                 action: :create
               )
    end
  end

  describe "update :process" do
    test "imports places from the repo GeoJSON file" do
      Req.Test.expect(__MODULE__, fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/kiddo-place/data-sources/main/places.geojson"
        assert Plug.Conn.get_req_header(conn, "authorization") == ["Bearer test-github-token"]

        Req.Test.json(conn, geojson([feature("first-feature")]))
      end)

      data_source = generate(data_source())

      assert {:ok, processed_data_source} = Ash.update(data_source, %{}, action: :process)
      assert processed_data_source.processing_status == :processed
      assert %DateTime{} = processed_data_source.last_processed_at

      assert {:ok, [place]} =
               Ash.read(Place, load: [:effective_visibility, :attribution], authorize?: false)

      assert place.data_source_id == data_source.id
      assert place.data_source_feature_id == "first-feature"
      assert place.name == "Rotdornallee"
      assert place.address.street == nil
      assert place.address.city == "Köln"
      assert place.latitude == 50.862769
      assert place.longitude == 6.999196
      assert place.source == nil
      assert place.attribution == "Test attribution"
      assert place.visibility == :public
      assert place.effective_visibility == :unlisted
    end

    test "does not send the GitHub token for other URLs" do
      Req.Test.expect(__MODULE__, fn conn ->
        assert Plug.Conn.get_req_header(conn, "authorization") == []

        Req.Test.json(conn, geojson([feature("non-github-feature")]))
      end)

      data_source = %{generate(data_source()) | url: "https://example.com/places.geojson"}

      assert {:ok, %DataSource{processing_status: :processed}} =
               Ash.update(data_source, %{}, action: :process)
    end
  end

  describe "update :reprocess" do
    test "upserts current features and unlists removed features" do
      Req.Test.expect(__MODULE__, fn conn ->
        Req.Test.json(conn, geojson([feature("first-feature", "Updated name")]))
      end)

      data_source = generate(data_source())

      first_place =
        generate(
          place(
            data_source_id: data_source.id,
            data_source_feature_id: "first-feature",
            name: "Old name",
            visibility: :unlisted
          )
        )

      removed_place =
        generate(
          place(
            data_source_id: data_source.id,
            data_source_feature_id: "removed-feature"
          )
        )

      assert {:ok, %DataSource{processing_status: :pending} = pending_data_source} =
               Ash.update(data_source, %{}, action: :reprocess)

      assert_triggered(pending_data_source, :process)

      assert %{success: 2, failure: 0, discard: 0, cancelled: 0} =
               schedule_and_run_triggers({DataSource, :process})

      updated_first_place = Ash.reload!(first_place, authorize?: false)
      updated_removed_place = Ash.reload!(removed_place, authorize?: false)

      assert updated_first_place.name == "Updated name"
      assert updated_first_place.visibility == :unlisted
      assert updated_removed_place.visibility == :unlisted
    end
  end

  describe "update :mark_failed" do
    test "stores the processing error" do
      data_source = generate(data_source())

      assert {:ok, failed_data_source} =
               Ash.update(data_source, %{},
                 action: :mark_failed,
                 private_arguments: %{error: %{"reason" => "invalid GeoJSON"}}
               )

      assert failed_data_source.processing_status == :failed
      assert failed_data_source.last_processing_error == "%{\"reason\" => \"invalid GeoJSON\"}"
    end
  end

  defp geojson(features) do
    %{
      "type" => "FeatureCollection",
      "features" => features
    }
  end

  defp feature(id, name \\ "Rotdornallee") do
    %{
      "type" => "Feature",
      "id" => id,
      "geometry" => %{
        "type" => "Point",
        "coordinates" => [6.999196, 50.862769]
      },
      "properties" => %{
        "name" => name,
        "address_street" => nil,
        "address_street_number" => nil,
        "address_postal_code" => nil,
        "address_city" => "Köln",
        "address_region" => "Nordrhein-Westfalen",
        "address_country" => "Deutschland"
      }
    }
  end
end
