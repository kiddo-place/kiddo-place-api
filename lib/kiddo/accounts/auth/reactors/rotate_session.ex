defmodule Kiddo.Accounts.Auth.Reactors.RotateSession do
  use Ash.Reactor, extensions: [Reactor.Dsl]

  alias AshAuthentication.Jwt
  alias Kiddo.Accounts.Auth.{RefreshToken, Session}
  alias Kiddo.Accounts.User

  @authentication_context %{
    private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}
  }

  ash do
    default_domain Kiddo.Accounts
  end

  input :refresh_token

  read_one :refresh_token_record, RefreshToken, :get_by_token do
    inputs %{token: input(:refresh_token)}
    authorize? false
    fail_on_not_found? true
  end

  bulk_update :consume_refresh_token, RefreshToken, :consume do
    initial value(Ash.Query.new(RefreshToken))
    inputs %{token_hash: result(:refresh_token_record, [:token_hash])}
    authorize? false
    authorize_query? false
    authorize_changeset_with :filter
    return_records? true
  end

  read_one :refresh_token_after_consume, RefreshToken, :get_by_token do
    inputs %{token: input(:refresh_token)}
    authorize? false
    fail_on_not_found? true
  end

  read_one :session, Session, :get_by_id do
    inputs %{id: result(:refresh_token_after_consume, [:session_id])}
    authorize? false
    fail_on_not_found? true
  end

  ash_step :rotation_state do
    argument :consume_result, result(:consume_refresh_token)
    argument :refresh_token, result(:refresh_token_after_consume)
    argument :session, result(:session)

    run fn %{consume_result: consume_result, refresh_token: refresh_token, session: session},
           _context ->
      cond do
        consume_result.records not in [nil, []] and session.status == :active ->
          {:ok, :active}

        not is_nil(refresh_token.consumed_at) ->
          {:ok, :reused}

        true ->
          {:ok, :invalid}
      end
    end
  end

  switch :rotate_or_revoke do
    on result(:rotation_state)

    matches? fn
      :active -> true
      _ -> false
    end do
      read_one :user, User, :get_by_id do
        inputs %{id: result(:session, [:user_id])}
        authorize? false
        fail_on_not_found? true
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

      create :replacement_refresh_token, RefreshToken, :create do
        inputs %{
          token_hash: result(:generate_refresh_token, [:token_hash]),
          user_id: result(:user, [:id]),
          session_id: result(:generate_refresh_token, [:session_id]),
          expires_at: result(:generate_refresh_token, [:expires_at])
        }

        authorize? false
      end

      step :rotate_or_revoke do
        argument :access_token, result(:issue_access_token, [:access_token])
        argument :access_claims, result(:issue_access_token, [:access_claims])
        argument :refresh_token, result(:generate_refresh_token, [:refresh_token])
        argument :refresh_token_expires_at, result(:generate_refresh_token, [:expires_at])
        wait_for :replacement_refresh_token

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
    end

    matches? fn
      :reused -> true
      _ -> false
    end do
      ash_step :revoke_reused_session do
        argument :session, result(:session)

        run fn
          %{session: %{status: :revoked}}, _context ->
            {:ok, :already_revoked}

          %{session: session}, _context ->
            case Ash.update(session,
                   action: :revoke,
                   domain: Kiddo.Accounts,
                   authorize?: false,
                   context: @authentication_context
                 ) do
              {:ok, _session} -> {:ok, :revoked}
              {:error, reason} -> {:error, reason}
            end
        end
      end

      step :rotate_or_revoke do
        wait_for :revoke_reused_session

        run fn _inputs, _context ->
          {:ok, %{error: :reuse_detected}}
        end
      end
    end

    default do
      step :rotate_or_revoke do
        run fn _inputs, _context ->
          {:ok, %{error: :invalid_grant}}
        end
      end
    end
  end

  return :rotate_or_revoke
end
