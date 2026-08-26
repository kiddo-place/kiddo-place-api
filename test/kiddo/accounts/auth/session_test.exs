defmodule Kiddo.Accounts.Auth.SessionTest do
  use Kiddo.DataCase, async: false

  require Ash.Query
  import Ash.Expr

  alias Kiddo.Accounts.Auth.{AccessToken, RefreshToken, Session}
  alias Kiddo.Accounts.Auth

  test "issues and rotates an access and refresh token pair" do
    assert {:ok, user} =
             Kiddo.Accounts.find_or_create_user_from_identity(
               "test",
               %{"sub" => Ecto.UUID.generate()}
             )

    user_id = user.id
    assert {:ok, original} = Kiddo.Accounts.issue_session_for_user(user_id)
    assert {:ok, replacement} = Kiddo.Accounts.rotate_session(original.refresh_token)

    assert is_binary(original.access_token)
    assert is_binary(replacement.access_token)
    assert replacement.refresh_token != original.refresh_token

    assert {:ok, [session]} = find_session(user_id)
    assert session.status == :active
    assert original.access_claims["sid"] == session.id

    assert {:ok, [stored_refresh_token]} = find_refresh_token(original.refresh_token)

    assert {:ok, stored_access_token} =
             Ash.get(AccessToken, original.access_claims["jti"], read_options())

    assert stored_refresh_token.session_id == session.id
    assert stored_access_token.session_id == session.id
  end

  test "detects refresh-token reuse" do
    assert {:ok, user} =
             Kiddo.Accounts.find_or_create_user_from_identity(
               "test",
               %{"sub" => Ecto.UUID.generate()}
             )

    assert {:ok, original} = Kiddo.Accounts.issue_session_for_user(user.id)
    assert {:ok, _replacement} = Kiddo.Accounts.rotate_session(original.refresh_token)

    assert {:error, :reuse_detected} = Auth.rotate_refresh_token(original.refresh_token)
    assert {:ok, [session]} = find_session(user.id)
    assert session.status == :revoked
    assert %DateTime{} = session.revoked_at
  end

  test "finds and revokes a refresh token's session" do
    assert {:ok, user} =
             Kiddo.Accounts.find_or_create_user_from_identity(
               "test",
               %{"sub" => Ecto.UUID.generate()}
             )

    assert {:ok, token_pair} = Kiddo.Accounts.issue_session_for_user(user.id)

    assert {:ok, refresh_token} =
             Kiddo.Accounts.find_refresh_token_by_token(token_pair.refresh_token)

    assert refresh_token.session_id
    assert :ok = Auth.revoke_token(token_pair.refresh_token, "refresh_token")

    assert {:ok, [session]} = find_session(user.id)
    assert session.status == :revoked
    assert %DateTime{} = session.revoked_at

    assert {:ok, nil} = Kiddo.Accounts.find_refresh_token_by_token("missing-refresh-token")
  end

  defp find_session(user_id) do
    Session
    |> Ash.Query.new()
    |> Ash.Query.filter(expr(user_id == ^user_id))
    |> Ash.read(
      domain: Kiddo.Accounts,
      context: %{private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}}
    )
  end

  defp find_refresh_token(refresh_token) do
    token_hash = :crypto.hash(:sha256, refresh_token)

    RefreshToken
    |> Ash.Query.new()
    |> Ash.Query.filter(expr(token_hash == ^token_hash))
    |> Ash.read(read_options())
  end

  defp read_options do
    [
      domain: Kiddo.Accounts,
      context: %{private: %{ash_authentication?: true, kiddo_refresh_tokens?: true}}
    ]
  end
end
