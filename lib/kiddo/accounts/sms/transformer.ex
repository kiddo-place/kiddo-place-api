defmodule Kiddo.Accounts.Sms.Transformer do
  @moduledoc false

  alias Ash.Resource
  alias AshAuthentication.Strategy.Custom.Helpers
  alias Spark.Dsl.Transformer

  @doc false
  def transform(strategy, dsl_state) do
    strategy =
      strategy
      |> Map.update!(:request_action_name, &(&1 || :request_sms_code))
      |> Map.update!(:verify_action_name, &(&1 || :verify_sms_code))

    request_action = build_request_action(strategy)
    verify_action = build_verify_action(strategy)

    dsl_state =
      dsl_state
      |> Transformer.add_entity([:actions], request_action)
      |> Transformer.add_entity([:actions], verify_action)
      |> Helpers.put_strategy(strategy)
      |> then(
        &Helpers.register_strategy_actions(
          [strategy.request_action_name, strategy.verify_action_name],
          &1,
          strategy
        )
      )

    {:ok, dsl_state}
  end

  @doc false
  def verify(_strategy, _dsl_state), do: :ok

  defp build_request_action(strategy) do
    Transformer.build_entity!(Resource.Dsl, [:actions, :action], :argument,
      name: :phone_number,
      type: :string,
      allow_nil?: false,
      public?: false,
      description: "The phone number in E.164 format."
    )
    |> then(fn phone_number ->
      Transformer.build_entity!(Resource.Dsl, [:actions], :action,
        name: strategy.request_action_name,
        arguments: [phone_number],
        run: Kiddo.Accounts.Sms.RequestAction,
        description: "Request an SMS verification code."
      )
    end)
  end

  defp build_verify_action(strategy) do
    arguments = [
      Transformer.build_entity!(Resource.Dsl, [:actions, :action], :argument,
        name: :phone_number,
        type: :string,
        allow_nil?: false,
        public?: false,
        description: "The phone number in E.164 format."
      ),
      Transformer.build_entity!(Resource.Dsl, [:actions, :action], :argument,
        name: :code,
        type: :string,
        allow_nil?: false,
        sensitive?: true,
        public?: false,
        description: "The six digit verification code."
      )
    ]

    Transformer.build_entity!(Resource.Dsl, [:actions], :action,
      name: strategy.verify_action_name,
      arguments: arguments,
      returns: :struct,
      constraints: [instance_of: strategy.resource],
      run: Kiddo.Accounts.Sms.VerifyAction,
      transaction?: true,
      touches_resources: [Kiddo.Accounts.PhoneAccount],
      description: "Verify an SMS code and sign the user in."
    )
  end
end
