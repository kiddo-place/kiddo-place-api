defmodule Kiddo.Places.DataSource do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Places,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshOban]

  alias Kiddo.Places.Place

  postgres do
    table "places_data_sources"
    repo Kiddo.Repo
  end

  oban do
    triggers do
      trigger :process do
        action :process

        where expr(processing_status == :pending)

        read_action :read
        worker_read_action :read

        queue :data_sources
        scheduler_cron "* * * * *"

        max_attempts 10
        backoff :exponential
        timeout 30_000

        worker_priority 1
        scheduler_priority 3
        record_limit 500

        worker_module_name __MODULE__.Process.Worker
        scheduler_module_name __MODULE__.Process.Scheduler
        shared_context [:job]
        on_error :mark_failed

        # oban job is marked as handled after all attempts failed.
        # we store the failure in the data source resource.
        on_error_fails_job? false
      end
    end
  end

  actions do
    defaults [:read]

    create :create do
      primary? true
      public? false
      accept [:name, :url, :place_visibility, :attribution]

      change run_oban_trigger(:process)
    end

    update :reprocess do
      public? false
      accept []
      require_atomic? false

      change set_attribute(:processing_status, :pending)
      change run_oban_trigger(:process)
    end

    update :process do
      public? false
      accept []
      require_atomic? false

      # Mark as processed before action runs. If processing fails, the transaction
      # rolls it back and the trigger can retry it.
      change set_attribute(:processing_status, :processed)
      change set_attribute(:last_processed_at, &DateTime.utc_now/0)

      change after_action(fn _changeset, data_source, context ->
               process_data_source(data_source, context)
             end)
    end

    update :mark_failed do
      public? false
      accept []
      require_atomic? false

      argument :error, :term do
        allow_nil? false
        public? false
      end

      change set_attribute(:processing_status, :failed)

      change fn changeset, _context ->
        error = Ash.Changeset.get_argument(changeset, :error)

        Ash.Changeset.change_attribute(
          changeset,
          :last_processing_error,
          inspect(error)
        )
      end
    end
  end

  policies do
    policy action(:read) do
      authorize_if always()
    end

    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? false
    end

    attribute :url, :string do
      allow_nil? false
      public? false
      constraints match: ~r/\Ahttps:\/\/raw\.githubusercontent\.com\/kiddo-place\/data-sources\//
    end

    attribute :place_visibility, :atom do
      allow_nil? false
      default :all_unlisted
      public? false
      constraints one_of: [:default, :all_unlisted]
    end

    attribute :processing_status, :atom do
      allow_nil? false
      default :pending
      public? false
      constraints one_of: [:pending, :processed, :failed]
    end

    attribute :attribution, :string do
      allow_nil? true
      default ""
      public? false
    end

    attribute :last_processed_at, :utc_datetime_usec do
      allow_nil? true
      public? false
    end

    attribute :last_processing_error, :string do
      allow_nil? true
      public? false
    end

    create_timestamp :created_at do
      public? true
    end

    update_timestamp :updated_at do
      public? true
    end
  end

  relationships do
    has_many :places, Kiddo.Places.Place do
      destination_attribute :data_source_id
    end
  end

  defp process_data_source(data_source, context) do
    with {:ok, geojson} <- download(data_source.url),
         {:ok, features} <- parse_features(geojson),
         {:ok, _result} <- upsert_places(data_source, features),
         {:ok, existing_places} <- read_places(data_source) do
      stale_places = stale_places(existing_places, features)

      case Ash.bulk_update(stale_places, :update, %{visibility: :unlisted},
             authorize?: false,
             domain: Kiddo.Places,
             scope: context
           ) do
        %{status: :success} -> {:ok, data_source}
        %{errors: errors} -> {:error, errors}
      end
    end
  end

  defp download(url) do
    config = Application.get_env(:kiddo, :places_data_source, []) |> Map.new()
    github_url? = github_data_source?(url)
    token = Map.get(config, :github_token)

    cond do
      github_url? and not (is_binary(token) and token != "") ->
        {:error, :missing_github_data_source_token}

      true ->
        with {:ok, response} <- request(url, if(github_url?, do: token)),
             {:ok, body} <- response_body(response) do
          {:ok, body}
        else
          {:error, error} -> {:error, error}
        end
    end
  end

  defp github_data_source?(url) do
    String.contains?(url, "github") and String.contains?(url, "kiddo-place")
  end

  defp request(url, token) do
    config = Application.get_env(:kiddo, :places_data_source, []) |> Map.new()
    req_options = Map.get(config, :req_options, [])

    request_options =
      [url: url]
      |> maybe_add_authorization_header(token)
      |> Keyword.merge(req_options)

    case Req.request(request_options, method: :get) do
      {:ok, %{status: status} = response} when status in 200..299 -> {:ok, response}
      {:ok, %{status: status, body: body}} -> {:error, {:github_request_failed, status, body}}
      {:error, reason} -> {:error, {:github_request_failed, reason}}
    end
  end

  defp maybe_add_authorization_header(options, token)
       when is_binary(token) and token != "" do
    Keyword.put(options, :headers, [{"authorization", "Bearer #{token}"}])
  end

  defp maybe_add_authorization_header(options, _token), do: options

  defp response_body(%{body: body}) when is_map(body), do: {:ok, body}
  defp response_body(%{body: body}) when is_binary(body), do: Jason.decode(body)

  defp parse_features(%{"type" => "FeatureCollection", "features" => features})
       when is_list(features) do
    Enum.reduce_while(features, {:ok, []}, fn feature, {:ok, parsed_features} ->
      case parse_feature(feature) do
        {:ok, parsed_feature} -> {:cont, {:ok, [parsed_feature | parsed_features]}}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
    |> case do
      {:ok, features} -> {:ok, Enum.reverse(features)}
      error -> error
    end
  end

  defp parse_features(_geojson), do: {:error, :invalid_geojson}

  defp parse_feature(%{
         "type" => "Feature",
         "id" => id,
         "geometry" => %{"type" => "Point", "coordinates" => [longitude, latitude]},
         "properties" => properties
       })
       when is_binary(id) and id != "" and is_map(properties) and is_number(longitude) and
              is_number(latitude) do
    with {:ok, name} <- required_property(properties, "name"),
         {:ok, city} <- required_property(properties, "address_city"),
         {:ok, region} <- required_property(properties, "address_region"),
         {:ok, country} <- required_property(properties, "address_country") do
      {:ok,
       %{
         data_source_feature_id: id,
         name: name,
         address: %{
           street: properties["address_street"],
           street_number: properties["address_street_number"],
           postal_code: properties["address_postal_code"],
           city: city,
           region: region,
           country: country
         },
         latitude: latitude,
         longitude: longitude
       }}
    end
  end

  defp parse_feature(_feature), do: {:error, :invalid_geojson_feature}

  defp required_property(properties, key) do
    case Map.get(properties, key) do
      value when is_binary(value) and value != "" -> {:ok, value}
      _ -> {:error, {:missing_geojson_property, key}}
    end
  end

  defp upsert_places(data_source, features) do
    inputs =
      Enum.map(features, fn feature ->
        Map.merge(feature, %{
          data_source_id: data_source.id,
          status: :published
        })
      end)

    case Ash.bulk_create(inputs, Place, :from_data_source,
           authorize?: false,
           domain: Kiddo.Places
         ) do
      %{status: :success} = result -> {:ok, result}
      %{errors: errors} -> {:error, errors}
    end
  end

  defp read_places(data_source) do
    Place
    |> Ash.Query.new()
    |> Ash.Query.do_filter(%{data_source_id: data_source.id})
    |> Ash.read(authorize?: false, domain: Kiddo.Places)
  end

  defp stale_places(existing_places, features) do
    feature_ids = MapSet.new(features, & &1.data_source_feature_id)

    Enum.reject(existing_places, fn place ->
      MapSet.member?(feature_ids, place.data_source_feature_id)
    end)
  end
end
