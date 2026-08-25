defmodule Kiddo.Accounts.Changes.StoreTokenChange do
  use Ash.Resource.Change

  alias Ash.{Changeset, Resource.Change}
  alias AshAuthentication.Jwt

  @impl true
  @spec change(Changeset.t(), keyword(), Change.context()) :: Changeset.t()
  def change(changeset, _opts, _context) do
    case Changeset.get_argument(changeset, :token) do
      token when is_binary(token) ->
        case Jwt.peek(token) do
          {:ok, %{"family_id" => family_id}} ->
            Changeset.change_attribute(changeset, :family_id, family_id)

          _ ->
            changeset
        end

      _ ->
        changeset
    end
  end
end
