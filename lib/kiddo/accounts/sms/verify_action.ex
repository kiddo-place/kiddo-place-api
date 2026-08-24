defmodule Kiddo.Accounts.Sms.VerifyAction do
  @moduledoc false

  use Ash.Resource.Actions.Implementation

  alias AshAuthentication.{Errors.AuthenticationFailed, Info, Jwt}

  @impl true
  def run(input, _opts, context) do
    phone_number = Ash.ActionInput.get_argument(input, :phone_number)
    code = Ash.ActionInput.get_argument(input, :code)

    with {:ok, user} <-
           Kiddo.Accounts.Sms.Authentication.verify_code(
             phone_number,
             code,
             context.source_context
           ),
         {:ok, token, _claims} <-
           Jwt.token_for_user(user, %{"purpose" => "user"}, [], context.source_context) do
      {:ok, Ash.Resource.put_metadata(user, :token, token)}
    else
      :error ->
        {:error, authentication_failed(input)}

      {:error, %AuthenticationFailed{} = error} ->
        {:error, error}

      {:error, _reason} ->
        {:error, authentication_failed(input)}
    end
  end

  defp authentication_failed(input) do
    strategy = Info.strategy_for_action!(input.resource, input.action.name)

    AuthenticationFailed.exception(
      strategy: strategy,
      caused_by: %{module: __MODULE__, action: :verify, message: "SMS verification failed"}
    )
  end
end
