defmodule Kiddo.Social.FriendCode do
  use Ash.Resource,
    otp_app: :kiddo,
    domain: Kiddo.Social,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshJsonApi.Resource, AshRateLimiter]

  @alphabet ~c"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  @code_length 6
  @static_invite_code "HEYKIDDO"

  @doc false
  def generate_code do
    :crypto.strong_rand_bytes(@code_length)
    |> :binary.bin_to_list()
    |> Enum.map(fn byte -> Enum.at(@alphabet, Bitwise.band(byte, 31)) end)
    |> List.to_string()
  end

  @doc false
  def normalize_code(code), do: code |> String.trim() |> String.upcase()

  @doc false
  def static_invite_code?(code), do: normalize_code(code) == @static_invite_code

  postgres do
    table "friend_codes"
    repo Kiddo.Repo

    references do
      reference :owner, on_delete: :delete
    end
  end

  json_api do
    type "friend_code"
  end

  rate_limit do
    backend Kiddo.RateLimiter

    action :validate,
      limit: 20,
      per: :timer.minutes(2),
      key: &Kiddo.RateLimiter.friend_code_validation_key/2,
      on: :before_transaction
  end

  actions do
    defaults [:read]

    action :validate, :map do
      argument :invite_code, :string, allow_nil?: false

      run fn input, _context ->
        invite_code = Ash.ActionInput.get_argument(input, :invite_code)

        if static_invite_code?(invite_code) do
          {:ok, %{valid: true}}
        else
          case Ash.get(__MODULE__, %{code: normalize_code(invite_code)},
                 authorize?: false,
                 not_found_error?: false
               ) do
            {:ok, nil} -> {:ok, %{valid: false}}
            {:ok, _friend_code} -> {:ok, %{valid: true}}
            {:error, error} -> {:error, error}
          end
        end
      end
    end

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

    policy action(:read) do
      forbid_unless Kiddo.Accounts.Policies.HasProfile
      error_message &Kiddo.Accounts.Policies.HasProfile.error_message/2
      authorize_if relates_to_actor_via(:owner)
    end

    policy action(:validate) do
      authorize_if actor_present()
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
