defmodule Kiddo.Accounts.Policies.HasProfile do
  @moduledoc "A reusable policy check for authenticated users with a profile."

  use Ash.Policy.SimpleCheck

  @impl true
  def describe(_opts), do: "actor has a profile"

  @impl true
  def match?(actor, _context, _opts), do: has_profile?(actor)

  def has_profile?(nil), do: false

  def has_profile?(actor) do
    case Map.get(actor, :profile) do
      nil -> false
      %Ash.NotLoaded{} -> load_profile?(actor)
      _profile -> true
    end
  end

  def error_message(_subject, %{actor: actor}) do
    if has_profile?(actor) do
      "forbidden"
    else
      Kiddo.Accounts.Errors.ProfileRequired.exception([])
    end
  end

  defp load_profile?(actor) do
    case Ash.load(actor, :profile, domain: Kiddo.Accounts, authorize?: false) do
      {:ok, loaded_actor} -> not is_nil(Map.get(loaded_actor, :profile))
      {:error, _error} -> false
    end
  end
end
