defmodule Kiddo.Accounts.Auth.Changes.StoreAccessTokenChange do
  use Ash.Resource.Change

  alias Ash.{Changeset, Resource.Change}
  alias AshAuthentication.Jwt

  @impl true
  @spec change(Changeset.t(), keyword(), Change.context()) :: Changeset.t()
  def change(changeset, _opts, _context) do
    case Changeset.get_argument(changeset, :token) do
      access_token when is_binary(access_token) ->
        case Jwt.peek(access_token) do
          {:ok, %{"sid" => session_id}} ->
            Changeset.change_attribute(changeset, :session_id, session_id)

          _ ->
            changeset
        end

      _ ->
        changeset
    end
  end
end
