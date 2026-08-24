defmodule Kiddo.Accounts.Sms do
  @moduledoc """
  AshAuthentication strategy for signing users in with an SMS verification code.
  """

  @entity %Spark.Dsl.Entity{
    name: :sms,
    describe: "Strategy for authenticating users with an SMS verification code",
    args: [{:optional, :name, :sms}],
    hide: [:name],
    target: __MODULE__,
    schema: [
      name: [
        type: :atom,
        doc: "Uniquely identifies the strategy.",
        required: true
      ],
      request_action_name: [
        type: :atom,
        doc: "The action used to request a verification code."
      ],
      verify_action_name: [
        type: :atom,
        doc: "The action used to verify a code and sign the user in."
      ]
    ]
  }

  defstruct name: :sms,
            request_action_name: nil,
            verify_action_name: nil,
            resource: nil,
            __spark_metadata__: nil

  use AshAuthentication.Strategy.Custom, entity: @entity

  alias __MODULE__.Transformer

  defdelegate transform(strategy, dsl_state), to: Transformer
  defdelegate verify(strategy, dsl_state), to: Transformer
end
