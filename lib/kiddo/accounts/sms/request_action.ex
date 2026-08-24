defmodule Kiddo.Accounts.Sms.RequestAction do
  @moduledoc false

  use Ash.Resource.Actions.Implementation

  @impl true
  def run(input, _opts, context) do
    phone_number = Ash.ActionInput.get_argument(input, :phone_number)

    Kiddo.Accounts.Sms.Authentication.request_code(phone_number, context.source_context)
  end
end
