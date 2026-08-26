defmodule Kiddo.Accounts.Auth.RefreshTokenTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.Auth.RefreshToken

  describe "read :read" do
    test "returns refresh tokens" do
      user = generate(user())
      session = generate(session(user))
      token = Ecto.UUID.generate()
      refresh_token = generate(refresh_token(user, session, token))

      assert {:ok,
              [%RefreshToken{id: refresh_token_id, user_id: user_id, session_id: session_id}]} =
               RefreshToken
               |> Ash.Query.for_read(:read, %{}, authorize?: false)
               |> Ash.read()

      assert refresh_token_id == refresh_token.id
      assert user_id == user.id
      assert session_id == session.id
    end
  end

  describe "read :get_by_token_hash" do
    test "returns a refresh token by its token hash" do
      user = generate(user())
      session = generate(session(user))
      token = Ecto.UUID.generate()
      refresh_token = generate(refresh_token(user, session, token))
      token_hash = :crypto.hash(:sha256, token)

      assert {:ok, [%RefreshToken{id: refresh_token_id, token_hash: ^token_hash}]} =
               RefreshToken
               |> Ash.Query.for_read(
                 :get_by_token_hash,
                 %{token_hash: token_hash},
                 authorize?: false
               )
               |> Ash.read()

      assert refresh_token_id == refresh_token.id
    end
  end

  describe "read :get_by_token" do
    test "returns a refresh token by its raw token" do
      user = generate(user())
      session = generate(session(user))
      token = Ecto.UUID.generate()
      refresh_token = generate(refresh_token(user, session, token))

      assert {:ok, [%RefreshToken{id: refresh_token_id}]} =
               RefreshToken
               |> Ash.Query.for_read(:get_by_token, %{token: token}, authorize?: false)
               |> Ash.read()

      assert refresh_token_id == refresh_token.id
    end

    test "returns no refresh token for an unknown token" do
      assert {:ok, []} =
               RefreshToken
               |> Ash.Query.for_read(
                 :get_by_token,
                 %{token: Ecto.UUID.generate()},
                 authorize?: false
               )
               |> Ash.read()
    end
  end

  describe "create :create" do
    test "creates a refresh token" do
      user = generate(user())
      session = generate(session(user))
      token = Ecto.UUID.generate()
      token_hash = :crypto.hash(:sha256, token)
      expires_at = DateTime.add(DateTime.utc_now(), 3600, :second)

      assert {:ok,
              %RefreshToken{
                token_hash: ^token_hash,
                user_id: user_id,
                session_id: session_id,
                expires_at: ^expires_at
              }} =
               Ash.create(
                 RefreshToken,
                 %{
                   token_hash: token_hash,
                   user_id: user.id,
                   session_id: session.id,
                   expires_at: expires_at
                 },
                 action: :create,
                 authorize?: false
               )

      assert user_id == user.id
      assert session_id == session.id
    end
  end

  describe "update :consume" do
    test "consumes an active refresh token" do
      user = generate(user())
      session = generate(session(user))
      token = Ecto.UUID.generate()
      refresh_token = generate(refresh_token(user, session, token))
      token_hash = :crypto.hash(:sha256, token)

      assert {:ok, %RefreshToken{id: refresh_token_id, consumed_at: %DateTime{}}} =
               Ash.update(
                 refresh_token,
                 %{token_hash: token_hash},
                 action: :consume,
                 authorize?: false
               )

      assert refresh_token_id == refresh_token.id
    end
  end

  describe "update :revoke" do
    test "revokes a refresh token" do
      user = generate(user())
      session = generate(session(user))
      refresh_token = generate(refresh_token(user, session, Ecto.UUID.generate()))

      assert {:ok, %RefreshToken{id: refresh_token_id, revoked_at: %DateTime{}}} =
               Ash.update(refresh_token, %{}, action: :revoke, authorize?: false)

      assert refresh_token_id == refresh_token.id
    end
  end

  describe "destroy :expunge_expired" do
    test "deletes an expired refresh token" do
      user = generate(user())
      session = generate(session(user))
      token = Ecto.UUID.generate()

      refresh_token =
        generate(
          refresh_token(user, session, token,
            expires_at: DateTime.add(DateTime.utc_now(), -1, :second)
          )
        )

      assert :ok = Ash.destroy(refresh_token, action: :expunge_expired, authorize?: false)

      assert {:ok, nil} =
               Ash.get(RefreshToken, refresh_token.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end
  end
end
