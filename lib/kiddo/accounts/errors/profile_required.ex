defmodule Kiddo.Accounts.Errors.ProfileRequired do
  @moduledoc "Raised when an authenticated user must create a profile first."

  use Splode.Error, class: :forbidden

  @message "A profile must be created before this action can be performed."

  def message(_error), do: @message
end
