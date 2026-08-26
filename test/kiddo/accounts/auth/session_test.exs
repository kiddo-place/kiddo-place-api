defmodule Kiddo.Accounts.Auth.SessionTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.Auth.{AccessToken, RefreshToken, Session}

  describe "read :read" do
    test "returns sessions" do
      user = generate(user())
      session = generate(session(user))

      assert {:ok, [%Session{id: session_id, user_id: user_id}]} =
               Session
               |> Ash.Query.for_read(:read, %{}, authorize?: false)
               |> Ash.read()

      assert session_id == session.id
      assert user_id == user.id
    end
  end

  describe "read :get_by_id" do
    test "returns a session by id" do
      user = generate(user())
      session = generate(session(user))

      assert {:ok, [%Session{id: session_id, user_id: user_id}]} =
               Session
               |> Ash.Query.for_read(:get_by_id, %{id: session.id}, authorize?: false)
               |> Ash.read()

      assert session_id == session.id
      assert user_id == user.id
    end
  end

  describe "create :create" do
    test "creates a session for a user" do
      user = generate(user())

      assert {:ok, %Session{user_id: user_id, status: :active}} =
               Ash.create(
                 Session,
                 %{user_id: user.id},
                 action: :create,
                 authorize?: false
               )

      assert user_id == user.id
    end
  end

  describe "action :issue_for_user" do
    test "issues an access and refresh token pair" do
      user = generate(user())
      user_id = user.id

      assert {:ok,
              %{
                access_token: access_token,
                access_claims: %{"jti" => jti, "sid" => session_id},
                refresh_token: refresh_token,
                refresh_token_expires_at: refresh_token_expires_at
              }} =
               Session
               |> Ash.ActionInput.for_action(
                 :issue_for_user,
                 %{user_id: user_id},
                 authorize?: false
               )
               |> Ash.run_action()

      assert is_binary(access_token)
      assert is_binary(refresh_token)
      assert %DateTime{} = refresh_token_expires_at

      assert {:ok, [%Session{id: ^session_id, user_id: ^user_id, status: :active}]} =
               read_session(session_id)

      assert {:ok, [%RefreshToken{session_id: ^session_id, user_id: ^user_id}]} =
               read_refresh_token(refresh_token)

      assert {:ok,
              %AccessToken{
                jti: ^jti,
                session_id: ^session_id,
                purpose: "user"
              }} = Ash.get(AccessToken, jti, authorize?: false)
    end
  end

  describe "action :rotate" do
    test "rotates a refresh token within its session" do
      user = generate(user())
      user_id = user.id

      assert {:ok, original} =
               Session
               |> Ash.ActionInput.for_action(
                 :issue_for_user,
                 %{user_id: user_id},
                 authorize?: false
               )
               |> Ash.run_action()

      assert {:ok, replacement} =
               Session
               |> Ash.ActionInput.for_action(
                 :rotate,
                 %{refresh_token: original.refresh_token},
                 authorize?: false
               )
               |> Ash.run_action()

      assert is_binary(replacement.access_token)
      assert is_binary(replacement.refresh_token)
      assert replacement.refresh_token != original.refresh_token
      assert replacement.access_claims["sid"] == original.access_claims["sid"]

      session_id = original.access_claims["sid"]
      assert {:ok, [%Session{id: ^session_id, status: :active}]} = read_session(session_id)

      assert {:ok, [%RefreshToken{consumed_at: %DateTime{}, session_id: ^session_id}]} =
               read_refresh_token(original.refresh_token)

      assert {:ok, [%RefreshToken{consumed_at: nil, session_id: ^session_id}]} =
               read_refresh_token(replacement.refresh_token)
    end

    test "revokes a session when a refresh token is reused" do
      user = generate(user())
      user_id = user.id

      assert {:ok, original} =
               Session
               |> Ash.ActionInput.for_action(
                 :issue_for_user,
                 %{user_id: user_id},
                 authorize?: false
               )
               |> Ash.run_action()

      assert {:ok, _replacement} =
               Session
               |> Ash.ActionInput.for_action(
                 :rotate,
                 %{refresh_token: original.refresh_token},
                 authorize?: false
               )
               |> Ash.run_action()

      assert {:ok, %{error: :reuse_detected}} =
               Session
               |> Ash.ActionInput.for_action(
                 :rotate,
                 %{refresh_token: original.refresh_token},
                 authorize?: false
               )
               |> Ash.run_action()

      session_id = original.access_claims["sid"]

      assert {:ok, [%Session{id: ^session_id, status: :revoked, revoked_at: %DateTime{}}]} =
               read_session(session_id)
    end
  end

  describe "update :revoke" do
    test "revokes an active session" do
      user = generate(user())
      session = generate(session(user))

      assert {:ok, %Session{id: session_id, status: :revoked, revoked_at: %DateTime{}}} =
               Ash.update(session, %{}, action: :revoke, authorize?: false)

      assert session_id == session.id
    end
  end

  defp read_session(session_id) do
    Session
    |> Ash.Query.for_read(:get_by_id, %{id: session_id}, authorize?: false)
    |> Ash.read()
  end

  defp read_refresh_token(refresh_token) do
    token_hash = :crypto.hash(:sha256, refresh_token)

    RefreshToken
    |> Ash.Query.for_read(:get_by_token_hash, %{token_hash: token_hash}, authorize?: false)
    |> Ash.read()
  end
end
