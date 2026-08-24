defimpl AshAuthentication.Strategy, for: Kiddo.Accounts.Sms do
  @moduledoc false

  alias AshAuthentication.Info

  import AshAuthentication.Plug.Helpers, only: [store_authentication_result: 2]

  @impl true
  def name(strategy), do: strategy.name

  @impl true
  def phases(_strategy), do: [:request, :verify]

  @impl true
  def actions(_strategy), do: [:request, :verify]

  @impl true
  def method_for_phase(_strategy, _phase), do: :post

  @impl true
  def routes(strategy) do
    subject_name = Info.authentication_subject_name!(strategy.resource)

    [
      {"/#{subject_name}/#{strategy.name}/request", :request},
      {"/#{subject_name}/#{strategy.name}/verify", :verify}
    ]
  end

  @impl true
  def plug(strategy, :request, conn) do
    params = Map.take(conn.params, ["phone_number"])
    store_authentication_result(conn, action(strategy, :request, params, []))
  end

  @impl true
  def plug(strategy, :verify, conn) do
    params = Map.take(conn.params, ["phone_number", "code"])
    store_authentication_result(conn, action(strategy, :verify, params, []))
  end

  @impl true
  def action(strategy, :request, params, options),
    do: run_action(strategy, strategy.request_action_name, params, options)

  @impl true
  def action(strategy, :verify, params, options),
    do: run_action(strategy, strategy.verify_action_name, params, options)

  @impl true
  def tokens_required?(_strategy), do: true

  defp run_action(strategy, action_name, params, options) do
    options = Keyword.put_new_lazy(options, :domain, fn -> Info.domain!(strategy.resource) end)

    context =
      options
      |> Keyword.get(:context, %{})
      |> Map.new()
      |> Map.update(
        :private,
        %{ash_authentication?: true},
        &Map.put(&1, :ash_authentication?, true)
      )

    options = Keyword.put(options, :private_arguments, normalize_params(params))

    strategy.resource
    |> Ash.ActionInput.new()
    |> Ash.ActionInput.set_context(context)
    |> Ash.ActionInput.for_action(action_name, %{}, options)
    |> Ash.run_action()
  end

  defp normalize_params(%{"phone_number" => phone_number, "code" => code}),
    do: %{phone_number: phone_number, code: code}

  defp normalize_params(%{"phone_number" => phone_number}), do: %{phone_number: phone_number}

  defp normalize_params(params), do: params
end
