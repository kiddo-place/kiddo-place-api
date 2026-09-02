defmodule Kiddo.Notifications.Notification do
  alias Kiddo.Notifications.{NotificationDelivery, PushRegistration}

  import Ash.Expr

  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Notifications,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource, AshOban]

  postgres do
    table "notifications"
    repo Kiddo.Repo

    custom_indexes do
      index [:created_at, :id],
        where: "status = 'pending'",
        name: "notifications_pending_index"
    end

    references do
      reference :recipient, on_delete: :delete, index?: true
      reference :event, on_delete: :delete, index?: true
    end
  end

  json_api do
    type "notification"
  end

  oban do
    triggers do
      trigger :process do
        action :process

        where expr(status == :pending)

        read_action :read_for_processing
        worker_read_action :read_for_processing

        queue :notifications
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
    defaults [:read]

    read :read_for_processing do
      public? false
      pagination required?: false, keyset?: true
    end

    create :create do
      public? false
      primary? true

      # dedupe behavior: upsert but don't update any fields
      upsert? true
      upsert_identity :unique_dedupe_key
      upsert_fields []

      accept [
        :title,
        :body,
        :category,
        :channel,
        :payload,
        :link,
        :dedupe_key,
        :recipient_id,
        :event_id
      ]

      change run_oban_trigger(:process)
    end

    update :process do
      public? false
      accept []
      require_atomic? false
      transaction? false

      change before_action(fn changeset, context ->
               with {:ok, push_registrations} <-
                      active_push_registrations(changeset.data, context),
                    :ok <- create_deliveries(changeset.data, push_registrations, context) do
                 changeset
               else
                 # If we failed, reject the changeset. It will retry, create all deliveries again,
                 # but dedupe the successful deliveries until all deliveries were created, or
                 # until all attempts are exhausted.
                 {:error, error} -> Ash.Changeset.add_error(changeset, error)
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

    policy action_type(:read) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:recipient)
    end

    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :title, :string do
      allow_nil? false
      public? true
    end

    attribute :body, :string do
      allow_nil? false
      public? true
    end

    attribute :category, :atom do
      allow_nil? true
      public? true
      constraints one_of: [:friend_request, :activity_created]
    end

    attribute :channel, :atom do
      allow_nil? true
      public? false
      constraints one_of: [:friend_request, :friend_activity]
    end

    attribute :payload, :map do
      allow_nil? false
      default %{}
    end

    attribute :link, :string do
      public? true
    end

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
    belongs_to :recipient, Kiddo.Accounts.User do
      allow_nil? false
      public? false
    end

    belongs_to :event, Kiddo.Events.Event do
      allow_nil? true
      public? false
    end
  end

  identities do
    identity :unique_dedupe_key, [:dedupe_key]
  end

  defp active_push_registrations(notification, context) do
    PushRegistration
    |> Ash.Query.for_read(:active_for_user, %{user_id: notification.recipient_id})
    |> Ash.read(authorize?: false, scope: context)
  end

  defp create_deliveries(notification, push_registrations, context) do
    errors =
      Enum.reduce(push_registrations, [], fn push_registration, errors ->
        attributes = %{
          notification_id: notification.id,
          push_registration_id: push_registration.id,
          dedupe_key: "#{notification.dedupe_key}:#{push_registration.id}"
        }

        case Ash.create(
               NotificationDelivery,
               attributes,
               action: :create,
               scope: context
             ) do
          {:ok, _delivery} ->
            errors

          {:error, error} ->
            [error | errors]
        end
      end)

    case errors do
      [] -> :ok
      errors -> {:error, {:delivery_creation_failed, Enum.reverse(errors)}}
    end
  end
end
