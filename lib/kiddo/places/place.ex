defmodule Kiddo.Places.Place do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Places,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  alias Kiddo.Places.Address

  postgres do
    table "places"
    repo Kiddo.Repo

    custom_indexes do
      index [:source]
    end

    custom_statements do
      statement :coordinates_gist_index do
        up "CREATE INDEX places_coordinates_gist_index ON places USING GIST ((ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)::geography));"
        down "DROP INDEX places_coordinates_gist_index;"
      end
    end

    references do
      reference :author, on_delete: :nilify, index?: true
      reference :data_source, on_delete: :nilify, index?: true
    end
  end

  json_api do
    type "place"

    default_fields [
      :name,
      :address,
      :latitude,
      :longitude,
      :status,
      :source,
      :attribution,
      :created_at,
      :updated_at
    ]
  end

  actions do
    defaults [:read]

    read :nearby do
      argument :latitude, :float, allow_nil?: false, constraints: [min: -90, max: 90]
      argument :longitude, :float, allow_nil?: false, constraints: [min: -180, max: 180]
      argument :radius_meters, :integer, allow_nil?: false, constraints: [min: 1, max: 100_000]

      filter expr(
               status == :published and
                 effective_visibility == :public and
                 fragment(
                   "ST_DWithin(ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, ?)",
                   longitude,
                   latitude,
                   ^arg(:longitude),
                   ^arg(:latitude),
                   ^arg(:radius_meters)
                 )
             )
    end

    create :create do
      public? false
      accept [:name, :address, :latitude, :longitude, :status, :source]
      change relate_actor(:author, allow_nil?: true)
    end

    create :from_data_source do
      public? false

      accept [
        :name,
        :address,
        :latitude,
        :longitude,
        :status,
        :data_source_id,
        :data_source_feature_id
      ]

      upsert? true
      upsert_identity :unique_data_source_feature

      upsert_fields [
        :name,
        :address,
        :latitude,
        :longitude,
        :status
      ]
    end

    update :update do
      public? false
      accept [:name, :address, :latitude, :longitude, :status, :visibility, :source]
    end

    destroy :destroy do
      public? false
    end
  end

  policies do
    policy action_type(:read) do
      # don't allow read/list access to places without a profile at all, not just filtered
      access_type :strict
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if always()
    end

    # TODO: create/update/destroy actions should only be usable by admins.
    # fix when there's some kind of deployed admin production dashboard.

    policy action(:create) do
      authorize_if always()
    end

    policy action(:update) do
      authorize_if always()
    end

    policy action(:destroy) do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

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

    attribute :status, :atom do
      allow_nil? false
      default :published
      public? true
      constraints one_of: [:published, :unlisted]
    end

    attribute :visibility, :atom do
      allow_nil? false
      default :public
      public? false
      constraints one_of: [:public, :unlisted]
    end

    attribute :source, :atom do
      allow_nil? true
      public? true
      constraints one_of: [:user, :data_source]
    end

    attribute :author_id, :uuid do
      allow_nil? true
      public? false
    end

    attribute :data_source_id, :uuid do
      allow_nil? true
      public? false
    end

    attribute :data_source_feature_id, :string do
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
    belongs_to :author, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? true
      public? false
    end

    belongs_to :data_source, Kiddo.Places.DataSource do
      define_attribute? false
      allow_nil? true
      public? false
    end
  end

  calculations do
    calculate :effective_visibility,
              :atom,
              expr(
                if(data_source.place_visibility == :all_unlisted, do: :unlisted, else: visibility)
              ) do
      constraints one_of: [:public, :unlisted]
    end

    calculate :attribution, :string, expr(data_source.attribution) do
      public? true
      allow_nil? true
    end
  end

  identities do
    identity :unique_data_source_feature, [:data_source_id, :data_source_feature_id]
  end
end
