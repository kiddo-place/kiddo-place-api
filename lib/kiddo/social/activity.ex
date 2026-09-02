defmodule Kiddo.Social.Activity do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource, AshOban]

  alias Kiddo.Places.PlaceSnapshot
  alias Kiddo.Social.ActivityEvent

  @end_activities_after_hours 3

  postgres do
    table "activities"
    repo Kiddo.Repo

    identity_wheres_to_sql one_active_activity_per_author: "status = 'active'"

    custom_indexes do
      index [:status, {:desc, :created_at}]
      index [:created_at]
    end

    references do
      reference :author, on_delete: :delete, index?: true
      reference :place, on_delete: :nilify, index?: true
    end
  end

  json_api do
    type "activity"
  end

  oban do
    triggers do
      trigger :process_stale do
        action :process_stale

        where expr(status == :active and created_at < ago(@end_activities_after_hours, :hour))

        read_action :read_for_processing
        worker_read_action :read_for_processing

        queue :stale_activities
        scheduler_cron "* * * * *"

        max_attempts 5
        backoff :exponential
        timeout 30_000

        worker_priority 1
        scheduler_priority 3
        record_limit 500

        worker_module_name __MODULE__.Process.Worker
        scheduler_module_name __MODULE__.Process.Scheduler
        shared_context [:job]

        # oban job is marked as handled after all attempts failed.
        # we store the failure in the event resource.
        on_error_fails_job? false
      end
    end
  end

  def created_event_dedupe_key(%__MODULE__{id: id}) do
    "activity.created:#{id}"
  end

  def event_payload(%__MODULE__{} = activity) do
    %{
      "activity_id" => activity.id,
      "place_id" => activity.place_id,
      "author_id" => activity.author_id,
      "note" => activity.note,
      "kids" => activity.kids,
      "place_snapshot" => activity.place_snapshot
    }
  end

  actions do
    defaults [:read]

    read :read_for_processing do
      public? false
      pagination required?: false, keyset?: true
    end

    create :create do
      accept [:note, :kids]
      argument :place_id, :uuid, allow_nil?: true
      argument :new_place, :map, allow_nil?: true
      validate present([:place_id, :new_place], exactly: 1)
      change relate_actor(:author, allow_nil?: true)
      change Kiddo.Social.Changes.StorePlaceSnapshot

      change {Kiddo.Events.Changes.RecordEvent,
              type: "activity.created",
              dedupe_key: &__MODULE__.created_event_dedupe_key/1,
              payload: &__MODULE__.event_payload/1}
    end

    update :update do
      public? false
      accept [:note, :kids]
    end

    update :end do
      public? false
      accept []
      change set_attribute(:status, :ended)
      change set_attribute(:ended_at, &DateTime.utc_now/0)
    end

    update :process_stale do
      public? false
      accept []
      require_atomic? false

      change before_action(fn changeset, context ->
               with {:ok, _activity_event} <-
                      Ash.create(
                        ActivityEvent,
                        %{
                          activity_id: changeset.data.id,
                          kind: :system_ended
                        },
                        action: :system_create,
                        scope: context
                      ) do
                 changeset
               else
                 {:error, error} -> Ash.Changeset.add_error(changeset, error)
               end
             end)
    end

    destroy :destroy do
      public? false
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action_type(:read) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:author)

      # allow friends to view their activities
      authorize_if relates_to_actor_via([:friendships_as_requester, :recipient])
      authorize_if relates_to_actor_via([:friendships_as_recipient, :requester])
    end

    policy action(:create) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relating_to_actor(:author)
    end

    policy action(:update) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:author)
    end

    policy action(:end) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:author)
    end

    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :place_snapshot, PlaceSnapshot do
      allow_nil? false
      public? true
    end

    attribute :note, :string do
      allow_nil? true
      public? true
    end

    attribute :kids, {:array, :string} do
      allow_nil? false
      public? true
    end

    attribute :status, :atom do
      allow_nil? false
      default :active
      public? true
      constraints one_of: [:active, :ended]
    end

    attribute :author_id, :uuid do
      allow_nil? true
      public? true
    end

    attribute :place_id, :uuid do
      allow_nil? true
      public? true
    end

    attribute :ended_at, :utc_datetime_usec do
      public? true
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
      public? true
    end

    belongs_to :place, Kiddo.Places.Place do
      define_attribute? false
      allow_nil? true
      public? true
    end

    has_many :activity_events, Kiddo.Social.ActivityEvent do
      destination_attribute :activity_id
      public? true
    end

    has_many :friendships_as_requester, Kiddo.Social.Friendship do
      source_attribute :author_id
      destination_attribute :requester_id
      public? false
    end

    has_many :friendships_as_recipient, Kiddo.Social.Friendship do
      source_attribute :author_id
      destination_attribute :recipient_id
      public? false
    end
  end

  identities do
    identity :one_active_activity_per_author, [:author_id] do
      where expr(status == :active)
      message "already has an active activity"
    end
  end
end
