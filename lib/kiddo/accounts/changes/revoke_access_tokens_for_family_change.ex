defmodule Kiddo.Accounts.Changes.RevokeAccessTokensForFamilyChange do
  use Ash.Resource.Change

  alias Ash.{Changeset, Resource.Change}

  import Ash.Expr

  @impl true
  @spec change(Changeset.t(), keyword(), Change.context()) :: Changeset.t()
  def change(changeset, _opts, _context) do
    family_id = Ash.Changeset.get_argument(changeset, :family_id)

    changeset
    |> Ash.Changeset.filter(expr(family_id == ^family_id and purpose == "user"))
    |> Changeset.change_attributes(purpose: "revocation")
  end

  @impl true
  def atomic(changeset, opts, context) do
    {:ok, change(changeset, opts, context)}
  end
end
