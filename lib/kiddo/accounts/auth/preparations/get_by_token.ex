defmodule Kiddo.Accounts.Auth.Preparations.GetByToken do
  use Ash.Resource.Preparation

  require Ash.Query
  import Ash.Expr

  @impl true
  def prepare(query, _opts, _context) do
    token = Ash.Query.get_argument(query, :token)
    token_hash = :crypto.hash(:sha256, token)

    Ash.Query.filter(query, expr(token_hash == ^token_hash))
  end
end
