defmodule Kiddo.Accounts.RefreshTokens do
  @moduledoc """
  Creates, rotates, and revokes opaque refresh tokens.

  Refresh token values are only returned to the caller that creates them. The
  database stores a SHA-256 digest so a database leak cannot be used directly
  as a refresh-token credential.
  """

  require Ash.Query
  import Ash.Expr

  alias AshAuthentication.Jwt
  alias Kiddo.Accounts.{RefreshToken, Token, User}

  @refresh_token_lifetime_seconds 60 * 60 * 24 * 365
  @authentication_context %{
    private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}
  }

  @type token_result :: %{
          access_token: String.t(),
          refresh_token: String.t(),
          access_claims: map(),
          refresh_token_expires_at: DateTime.t()
        }

  @spec issue_for_user(Ash.Resource.record()) :: {:ok, token_result()} | {:error, term()}
  def issue_for_user(user) do
    case Ash.transact([RefreshToken, Token, User], fn ->
           issue_tokens(user, Ecto.UUID.generate())
         end) do
      {:ok, result} -> result
      {:error, reason} -> {:error, reason}
    end
  end

  @spec rotate(String.t()) :: {:ok, token_result()} | {:error, :invalid_grant | term()}
  def rotate(refresh_token) when is_binary(refresh_token) do
    token_hash = hash(refresh_token)

    result =
      Ash.transact([RefreshToken, Token, User], fn ->
        case consume(token_hash) do
          {:ok, [refresh_token_record]} ->
            with {:ok, user} <- get_user(refresh_token_record.user_id),
                 {:ok, result} <- issue_tokens(user, refresh_token_record.family_id) do
              {:ok, result}
            end

          {:ok, []} ->
            handle_failed_rotation(token_hash)

          {:error, reason} ->
            {:error, reason}
        end
      end)

    case result do
      {:ok, {:ok, tokens}} -> {:ok, tokens}
      {:ok, :invalid_grant} -> {:error, :invalid_grant}
      {:ok, :reuse_detected} -> {:error, :reuse_detected}
      {:ok, {:error, reason}} -> {:error, reason}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec revoke(String.t()) :: {:ok, :revoked | :not_found} | {:error, term()}
  def revoke(refresh_token) when is_binary(refresh_token) do
    token_hash = hash(refresh_token)

    case Ash.transact([RefreshToken, Token], fn ->
           case find_refresh_token(token_hash) do
             {:ok, [%{family_id: family_id}]} ->
               case revoke_family(family_id) do
                 :ok -> :revoked
                 {:error, reason} -> {:error, reason}
               end

             {:ok, []} ->
               :not_found

             {:error, reason} ->
               {:error, reason}
           end
         end) do
      {:ok, :revoked} -> {:ok, :revoked}
      {:ok, :not_found} -> {:ok, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec hash(String.t()) :: binary()
  def hash(token), do: :crypto.hash(:sha256, token)

  defp issue_tokens(user, family_id) do
    with {:ok, access_token, access_claims} <-
           Jwt.token_for_user(user, %{"family_id" => family_id, "purpose" => "user"}),
         {:ok, refresh_token, refresh_token_expires_at} <- create_refresh_token(user, family_id) do
      {:ok,
       %{
         access_token: access_token,
         access_claims: access_claims,
         refresh_token: refresh_token,
         refresh_token_expires_at: refresh_token_expires_at
       }}
    else
      :error -> {:error, :token_issue_failed}
      {:error, reason} -> {:error, reason}
    end
  end

  defp create_refresh_token(user, family_id) do
    refresh_token = generate_token()
    expires_at = DateTime.add(DateTime.utc_now(), @refresh_token_lifetime_seconds, :second)

    case Ash.create(
           RefreshToken,
           %{
             token_hash: hash(refresh_token),
             user_id: user.id,
             family_id: family_id,
             expires_at: expires_at
           },
           action: :create,
           domain: Kiddo.Accounts,
           context: @authentication_context
         ) do
      {:ok, _record} -> {:ok, refresh_token, expires_at}
      {:error, reason} -> {:error, reason}
    end
  end

  defp consume(token_hash) do
    RefreshToken
    |> Ash.Query.new()
    |> Ash.bulk_update(
      :consume,
      %{"token_hash" => token_hash},
      bulk_options(return_records?: true)
    )
    |> case do
      %{status: :success, records: records} -> {:ok, records || []}
      %{status: status, errors: errors} -> {:error, {status, errors}}
    end
  end

  defp handle_failed_rotation(token_hash) do
    case find_refresh_token(token_hash) do
      {:ok, [%{consumed_at: consumed_at, family_id: family_id}]} when not is_nil(consumed_at) ->
        case revoke_family(family_id) do
          :ok -> :reuse_detected
          {:error, reason} -> {:error, reason}
        end

      {:ok, _records} ->
        :invalid_grant

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp revoke_family(family_id) do
    with :ok <- revoke_refresh_token_family(family_id),
         :ok <- revoke_access_token_family(family_id) do
      :ok
    end
  end

  defp revoke_refresh_token_family(family_id) do
    case Ash.bulk_update(
           Ash.Query.new(RefreshToken),
           :revoke_family,
           %{"family_id" => family_id},
           bulk_options()
         ) do
      %{status: :success} -> :ok
      %{status: status, errors: errors} -> {:error, {status, errors}}
    end
  end

  defp revoke_access_token_family(family_id) do
    case Ash.bulk_update(
           Ash.Query.new(Token),
           :revoke_for_family,
           %{"family_id" => family_id},
           bulk_options()
         ) do
      %{status: :success} -> :ok
      %{status: status, errors: errors} -> {:error, {status, errors}}
    end
  end

  defp find_refresh_token(token_hash) do
    query =
      RefreshToken
      |> Ash.Query.new()
      |> Ash.Query.filter(expr(token_hash == ^token_hash))

    Ash.read(query, read_options())
  end

  defp get_user(user_id), do: Ash.get(User, user_id, read_options())

  defp generate_token do
    :crypto.strong_rand_bytes(32)
    |> Base.url_encode64(padding: false)
  end

  defp read_options, do: [domain: Kiddo.Accounts, context: @authentication_context]

  defp bulk_options(overrides \\ []) do
    [
      domain: Kiddo.Accounts,
      context: @authentication_context,
      strategy: [:atomic],
      authorize_query?: false,
      authorize_changeset_with: :filter,
      return_records?: false
    ]
    |> Keyword.merge(overrides)
  end
end
