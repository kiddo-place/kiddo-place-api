defmodule Kiddo.Social.FriendCode do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource]

  @alphabet ~c"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  @code_length 6

  @doc false
  def generate_code do
    :crypto.strong_rand_bytes(@code_length)
    |> :binary.bin_to_list()
    |> Enum.map(fn byte -> Enum.at(@alphabet, Bitwise.band(byte, 31)) end)
    |> List.to_string()
  end

  postgres do
    table "friend_codes"
    repo Kiddo.Repo
  end

  json_api do
    type "friend_code"
  end

  actions do
    defaults [:read]

    create :create do
      public? false
      accept [:owner_id]
      change set_attribute(:code, &__MODULE__.generate_code/0)
    end
  end

  policies do
    bypass private_action?() do
      authorize_if always()
    end

    policy action_type(:read) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:owner)
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :code, :string do
      allow_nil? false
      public? true
    end

    attribute :owner_id, :uuid do
      allow_nil? false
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
    belongs_to :owner, Kiddo.Accounts.User do
      define_attribute? false
      allow_nil? false
      public? false
    end
  end

  identities do
    identity :unique_owner, [:owner_id]
    identity :unique_code, [:code]
  end
end
