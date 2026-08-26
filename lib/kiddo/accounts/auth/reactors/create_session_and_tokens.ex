defmodule Kiddo.Accounts.Auth.Reactors.CreateSessionAndTokens do
  use Ash.Reactor

  alias AshAuthentication.Jwt
  alias Kiddo.Accounts.Auth.{RefreshToken, Session}
  alias Kiddo.Accounts.User

  ash do
    default_domain Kiddo.Accounts
  end

  input :user_id

  read_one :user, User, :get_by_id do
    inputs %{id: input(:user_id)}
    authorize? false
    fail_on_not_found? true
  end

  create :session, Session, :create do
    inputs %{user_id: result(:user, [:id])}
    authorize? false
  end

  ash_step :issue_access_token do
    argument :user, result(:user)
    argument :session, result(:session)

    run fn %{user: user, session: session}, _context ->
      case Jwt.token_for_user(user, %{"sid" => session.id, "purpose" => "user"}) do
        {:ok, access_token, access_claims} ->
          {:ok, %{access_token: access_token, access_claims: access_claims}}

        :error ->
          {:error, :access_token_issue_failed}
      end
    end
  end

  ash_step :generate_refresh_token do
    argument :session, result(:session)

    run fn %{session: session}, _context ->
      refresh_token =
        :crypto.strong_rand_bytes(32)
        |> Base.url_encode64(padding: false)

      expires_at = DateTime.add(DateTime.utc_now(), 60 * 60 * 24 * 365, :second)

      {:ok,
       %{
         token_hash: :crypto.hash(:sha256, refresh_token),
         refresh_token: refresh_token,
         expires_at: expires_at,
         session_id: session.id
       }}
    end
  end

  create :refresh_token, RefreshToken, :create do
    inputs %{
      token_hash: result(:generate_refresh_token, [:token_hash]),
      user_id: result(:user, [:id]),
      session_id: result(:generate_refresh_token, [:session_id]),
      expires_at: result(:generate_refresh_token, [:expires_at])
    }

    authorize? false
  end

  step :session_result do
    argument :access_token, result(:issue_access_token, [:access_token])
    argument :access_claims, result(:issue_access_token, [:access_claims])
    argument :refresh_token, result(:generate_refresh_token, [:refresh_token])
    argument :refresh_token_expires_at, result(:generate_refresh_token, [:expires_at])

    run fn inputs, _context ->
      {:ok,
       %{
         access_token: inputs.access_token,
         access_claims: inputs.access_claims,
         refresh_token: inputs.refresh_token,
         refresh_token_expires_at: inputs.refresh_token_expires_at
       }}
    end
  end

  return :session_result
end
