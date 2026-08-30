defmodule Kiddo.Accounts.Auth.UserIdentity do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Accounts,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshAuthentication.UserIdentity]

  user_identity do
    user_resource Kiddo.Accounts.User
  end

  postgres do
    table "user_identities"
    repo Kiddo.Repo

    references do
      reference :user, on_delete: :delete, index?: true
    end
  end

  actions do
    read :find_by_strategy_and_uid do
      argument :strategy, :string, allow_nil?: false
      argument :uid, :string, allow_nil?: false
      public? false

      filter expr(strategy == ^arg(:strategy) and uid == ^arg(:uid))
    end
  end

  policies do
    bypass AshAuthentication.Checks.AshAuthenticationInteraction do
      authorize_if always()
    end
  end

  attributes do
    attribute :user_id, :uuid do
      allow_nil? false
      writable? true
    end
  end
end
