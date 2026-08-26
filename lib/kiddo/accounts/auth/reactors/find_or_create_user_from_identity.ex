defmodule Kiddo.Accounts.Auth.Reactors.FindOrCreateUserFromIdentity do
  use Ash.Reactor, extensions: [Reactor.Dsl]

  alias Kiddo.Accounts.Auth.UserIdentity
  alias Kiddo.Accounts.User

  ash do
    default_domain Kiddo.Accounts
  end

  input :provider
  input :user_info

  ash_step :uid do
    argument :user_info, input(:user_info)

    run fn %{user_info: user_info}, _context ->
      case Map.fetch(user_info, "sub") do
        {:ok, uid} when is_binary(uid) and uid != "" -> {:ok, uid}
        _ -> {:error, :invalid_identity}
      end
    end
  end

  read :identity, UserIdentity, :find_by_strategy_and_uid do
    inputs %{strategy: input(:provider), uid: result(:uid)}
    authorize? false
  end

  ash_step :identity_state do
    argument :identities, result(:identity)

    run fn
      %{identities: []}, _context ->
        {:ok, :new}

      %{identities: [_identity]}, _context ->
        {:ok, :existing}

      %{identities: _identities}, _context ->
        {:error, :invalid_identity}
    end
  end

  switch :find_or_create_user do
    on result(:identity_state)

    matches? &(&1 == :existing) do
      ash_step :existing_user_id do
        argument :identities, result(:identity)

        run fn %{identities: [%{user_id: user_id}]}, _context ->
          {:ok, user_id}
        end
      end

      read_one :existing_user, User, :get_by_id do
        inputs %{id: result(:existing_user_id)}
        authorize? false
        fail_on_not_found? true
      end

      step :find_or_create_user do
        argument :user, result(:existing_user)

        run fn %{user: user}, _context ->
          {:ok, user}
        end
      end
    end

    matches? &(&1 == :new) do
      create :new_user, User, :create_from_identity do
        authorize? false
      end

      create :identity, UserIdentity, :upsert do
        inputs %{
          strategy: input(:provider),
          user_info: input(:user_info),
          oauth_tokens: value(%{}),
          user_id: result(:new_user, [:id])
        }

        authorize? false
      end

      step :find_or_create_user do
        argument :user, result(:new_user)
        wait_for :identity

        run fn %{user: user}, _context ->
          {:ok, user}
        end
      end
    end

    default do
      step :find_or_create_user do
        run fn _inputs, _context ->
          {:error, :invalid_identity}
        end
      end
    end
  end

  return :find_or_create_user
end
