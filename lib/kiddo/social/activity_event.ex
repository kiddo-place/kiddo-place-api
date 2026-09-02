defmodule Kiddo.Social.ActivityEvent do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  alias Kiddo.Social.Activity

  postgres do
    table "activity_events"
    repo Kiddo.Repo

    custom_indexes do
      index [:activity_id, {:desc, :created_at}]
      index [:created_at]
    end

    references do
      reference :author, on_delete: :delete, index?: true
      reference :activity, on_delete: :delete
    end
  end

  json_api do
    type "activity_event"
  end

  actions do
    defaults [:read]

    create :create do
      primary? true
      accept [:kind]
      argument :activity_id, :uuid, allow_nil?: false

      validate one_of(:kind, [:ended])
      change manage_relationship(:activity_id, :activity, type: :append_and_remove)
      change relate_actor(:author, allow_nil?: true)

      change after_action(fn _changeset, event, context ->
               case event.kind do
                 :ended ->
                   with {:ok, activity} <-
                          Ash.get(Activity, event.activity_id, scope: context),
                        {:ok, _ended_activity} <-
                          Ash.update(activity, %{}, action: :end, scope: context) do
                     {:ok, event}
                   end

                 _other_type ->
                   {:ok, event}
               end
             end)
    end

    create :system_create do
      public? false
      accept [:activity_id]

      argument :kind, :atom, allow_nil?: false
      validate one_of(:kind, [:system_ended])
      change set_attribute(:kind, arg(:kind))

      change after_action(fn _changeset, event, context ->
               case event.kind do
                 :system_ended ->
                   with {:ok, activity} <-
                          Ash.get(Activity, event.activity_id, scope: context, authorize?: false),
                        {:ok, _ended_activity} <-
                          Ash.update(activity, %{},
                            action: :end,
                            scope: context,
                            authorize?: false
                          ) do
                     {:ok, event}
                   end

                 _other_type ->
                   {:ok, event}
               end
             end)
    end

    # no updating (yet)
    # update :update do
    #   accept []
    #   public? true
    # end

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
      authorize_if relates_to_actor_via([:activity, :author])
    end

    policy action(:create) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via([:activity, :author])
    end

    policy action(:destroy) do
      # this is only for admins right now. it's not publicly exposed
      authorize_if always()
    end

    bypass private_action?() do
      authorize_if always()
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :kind, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:ended, :system_ended]
    end

    attribute :author_id, :uuid do
      allow_nil? true
      public? true
    end

    attribute :activity_id, :uuid do
      allow_nil? false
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
      public? false
    end

    belongs_to :activity, Kiddo.Social.Activity do
      define_attribute? false
      allow_nil? false
      public? false
    end
  end
end
