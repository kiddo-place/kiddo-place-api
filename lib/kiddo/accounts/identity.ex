defmodule Kiddo.Accounts.Identity do
  @moduledoc """
  Resolves external authentication identities to local users, either by finding
  the existing user connected to an identity, or by creating a new user.
  """

  require Ash.Query

  alias Kiddo.Accounts.{User, UserIdentity}

  import Ash.Expr

  @spec find_or_create_user(atom() | String.t(), map()) ::
          {:ok, Ash.Resource.record()} | {:error, term()}
  def find_or_create_user(provider, user_info) do
    strategy = to_string(provider)
    uid = Map.get(user_info, "sub")

    with {:ok, identity} <- find_identity(strategy, uid) do
      Ash.get(User, identity.user_id, domain: Kiddo.Accounts, context: ash_context())
    else
      {:error, :not_found} -> create_user_with_identity(strategy, user_info)
      {:error, reason} -> {:error, reason}
    end
  end

  defp find_identity(strategy, uid) do
    query =
      UserIdentity
      |> Ash.Query.new()
      |> Ash.Query.filter(expr(strategy == ^strategy and uid == ^uid))

    case Ash.read(query, domain: Kiddo.Accounts, context: ash_context()) do
      {:ok, [identity]} -> {:ok, identity}
      {:ok, []} -> {:error, :not_found}
      {:ok, _identities} -> {:error, :invalid_identity}
      {:error, reason} -> {:error, reason}
    end
  end

  defp create_user_with_identity(strategy, user_info) do
    with {:ok, user} <-
           Ash.create(User, %{},
             action: :create_from_identity,
             domain: Kiddo.Accounts,
             context: ash_context()
           ),
         {:ok, _identity} <-
           Ash.create(
             UserIdentity,
             %{
               strategy: strategy,
               user_info: user_info,
               oauth_tokens: %{},
               user_id: user.id
             },
             action: :upsert,
             domain: Kiddo.Accounts,
             context: ash_context()
           ) do
      {:ok, user}
    end
  end

  defp ash_context, do: %{private: %{ash_authentication?: true}}
end
