defmodule Kiddo.JsonApiErrorHandler do
  @messages %{
    "profile_required" => "A profile must be created before this action can be performed.",
    "conflict" => "The record could not be updated because it is stale.",
    "rate_limit_exceeded" => "Rate limit exceeded"
  }

  def handle_error(%AshJsonApi.Error{code: code, detail: detail} = error, _context) do
    message = Map.get(@messages, code, detail)

    if is_binary(message) do
      %{error | detail: Gettext.dgettext(Kiddo.Gettext, "errors", message)}
    else
      error
    end
  end
end
