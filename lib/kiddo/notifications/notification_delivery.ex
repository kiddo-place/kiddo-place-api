defmodule Kiddo.Notifications.NotificationDelivery do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Notifications,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshOban]

  postgres do
    table "notification_deliveries"
    repo Kiddo.Repo

    custom_indexes do
      index [:created_at, :id],
        where: "status = 'pending'",
        name: "notification_deliveries_pending_index"
    end

    references do
      reference :notification, on_delete: :delete, index?: true
      reference :push_registration, on_delete: :delete, index?: true
    end
  end

  oban do
    triggers do
      trigger :process do
        action :process

        where expr(status == :pending)

        read_action :read
        worker_read_action :read

        queue :notification_deliveries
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
        # we store the failure in the notification resource.
        on_error_fails_job? false
      end
    end
  end

  actions do
    read :read do
      public? false
      primary? true
      pagination required?: false, keyset?: true
    end

    create :create do
      public? false
      primary? true

      # dedupe behavior: upsert but don't update any fields
      upsert? true
      upsert_identity :unique_dedupe_key
      upsert_fields []

      accept [:notification_id, :push_registration_id, :dedupe_key]

      change run_oban_trigger(:process)
    end

    update :process do
      public? false
      accept []
      require_atomic? false

      # Mark as processed before action runs. If the handler
      # fails, the transaction rolls it back and it remains pending.
      change set_attribute(:status, :processed)
      change set_attribute(:processed_at, &DateTime.utc_now/0)

      change after_action(fn _changeset, delivery, context ->
               process_delivery(delivery, context)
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

    update :mark_result_sent do
      public? false
      accept []
      require_atomic? false
      change set_attribute(:result, :sent)
    end

    update :mark_result_invalidated do
      public? false
      accept []
      require_atomic? false
      change set_attribute(:result, :invalidated)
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

    attribute :status, :atom do
      allow_nil? false
      default :pending
      public? false
      constraints one_of: [:pending, :processed, :failed]
    end

    attribute :dedupe_key, :string do
      allow_nil? false
      public? false
      default &Ecto.UUID.generate/0
    end

    attribute :processed_at, :utc_datetime_usec do
      public? false
    end

    attribute :result, :atom do
      allow_nil? true
      public? false
      constraints one_of: [:sent, :invalidated]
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
    belongs_to :notification, Kiddo.Notifications.Notification do
      allow_nil? false
      public? false
    end

    belongs_to :push_registration, Kiddo.Notifications.PushRegistration do
      allow_nil? false
      public? false
    end
  end

  identities do
    identity :unique_dedupe_key, [:dedupe_key]
  end

  defp process_delivery(delivery, context) do
    with {:ok, notification, push_registration} <- load_relations(delivery, context),
         {:ok, result} <- send_push(notification, push_registration),
         {:ok} <- handle_push_result(result, delivery, push_registration, context) do
      {:ok, delivery}
    end
  end

  defp load_relations(delivery, context) do
    case Ash.load(delivery, [:notification, :push_registration],
           authorize?: false,
           scope: context
         ) do
      {:ok,
       %{
         notification: notification,
         push_registration: push_registration
       }} ->
        {:ok, notification, push_registration}

      {:error, error} ->
        {:error, error}
    end
  end

  defp send_push(notification, push_registration) do
    case Kiddo.Notifications.send_push_notification(notification, push_registration) do
      :ok ->
        {:ok, :sent}

      {:error, {:invalid_registration, _details}} ->
        {:ok, :invalid}

      {:error, error} ->
        {:error, error}
    end
  end

  defp handle_push_result(:sent, delivery, _push_registration, context) do
    update_delivery(:mark_result_sent, delivery, context)
  end

  defp handle_push_result(:invalid, delivery, push_registration, context) do
    with {:ok} <- invalidate_registration(push_registration, context),
         {:ok} <- update_delivery(:mark_result_invalidated, delivery, context) do
      {:ok}
    else
      _ ->
        # always succeed to prevent sending duplicate notifications
        {:ok}
    end
  end

  defp invalidate_registration(push_registration, context) do
    case Ash.update(push_registration, %{},
           action: :invalidate,
           authorize?: false,
           scope: context
         ) do
      {:ok, _invalidated_registration} -> {:ok}
      {:error, error} -> {:error, error}
    end
  end

  defp update_delivery(action, delivery, context) do
    case Ash.update(delivery, %{},
           action: action,
           authorize?: false,
           scope: context
         ) do
      {:ok, _updated_registration} ->
        {:ok}

      _ ->
        # we never fail to prevent sending duplicate notifications
        {:ok}
    end
  end
end
