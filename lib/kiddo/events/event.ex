defmodule Kiddo.Events.Event do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Events,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshOban]

  postgres do
    table "events"
    repo Kiddo.Repo

    custom_indexes do
      index [:aggregate_id, {:desc, :created_at}],
        name: "events_aggregate_created_at_index"

      index [:created_at, :id],
        where: "status = 'pending'",
        name: "events_pending_index"

      index [:type, {:desc, :created_at}],
        name: "events_type_created_at_index"
    end

    references do
      reference :actor, on_delete: :nilify, index?: true
    end
  end

  oban do
    triggers do
      trigger :process do
        action :process

        where expr(status == :pending)

        read_action :read
        worker_read_action :read

        queue :events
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
        # we store the failure in the event resource.
        on_error_fails_job? false
      end
    end
  end

  actions do
    read :read do
      primary? true
      public? false
      pagination required?: false, keyset?: true
    end

    create :record do
      primary? true
      public? false
      accept [:type, :aggregate_id, :dedupe_key, :actor_id, :payload]

      # dedupe behavior: upsert but don't update any fields
      upsert? true
      upsert_identity :unique_dedupe_key
      upsert_fields []

      change run_oban_trigger(:process)
    end

    update :process do
      public? false
      accept []
      require_atomic? false
      transaction? false

      change before_action(fn changeset, context ->
               # IMPORTANT: Because jobs can retry, the event dispatcher must be idempotent.
               case Kiddo.Events.EventDispatcher.dispatch(changeset.data, context) do
                 :ok ->
                   changeset

                 {:error, error} ->
                   # If we failed, reject the changeset.
                   # It will retry and call the event dispatcher again.
                   # *The event dispatcher must be idempotent!*
                   Ash.Changeset.add_error(changeset, error)
               end
             end)

      change set_attribute(:status, :processed)
      change set_attribute(:processed_at, &DateTime.utc_now/0)
    end

    update :mark_failed do
      public? false
      accept []
      require_atomic? false

      argument :error, :term do
        allow_nil? false
        public? false
      end

      change set_attribute(:status, :failed)
      change set_attribute(:failed_at, &DateTime.utc_now/0)

      change fn changeset, _context ->
        error = Ash.Changeset.get_argument(changeset, :error)

        Ash.Changeset.change_attribute(
          changeset,
          :last_error,
          inspect(error)
        )
      end
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :type, :string do
      allow_nil? false
      public? false

      constraints match: ~r/^[a-z_]*\.[a-z_]*/
    end

    attribute :aggregate_id, :uuid do
      allow_nil? false
      public? false
    end

    attribute :dedupe_key, :string do
      allow_nil? false
      public? false
    end

    attribute :actor_id, :uuid do
      allow_nil? true
      public? false
    end

    attribute :payload, :map do
      allow_nil? false
      public? false
    end

    attribute :status, :atom do
      allow_nil? false
      default :pending
      public? false
      constraints one_of: [:pending, :processed, :failed]
    end

    attribute :processed_at, :utc_datetime_usec do
      public? false
    end

    attribute :failed_at, :utc_datetime_usec do
      public? false
    end

    attribute :last_error, :string do
      public? false
    end

    create_timestamp :created_at
    update_timestamp :updated_at
  end

  relationships do
    belongs_to :actor, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? true
      public? false
    end
  end

  identities do
    identity :unique_dedupe_key, [:dedupe_key]
  end
end
