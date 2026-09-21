defmodule Kiddo.AccountsTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.Auth.{RefreshToken, Session, UserIdentity, Verification}
  alias Kiddo.Accounts.User

  describe "find_refresh_token_by_token/1" do
    test "finds a refresh token through the domain interface" do
      user = generate(user())
      session = generate(session(user))
      token = Ecto.UUID.generate()
      refresh_token = generate(refresh_token(user, session, token))

      assert {:ok, %RefreshToken{id: refresh_token_id}} =
               Kiddo.Accounts.find_refresh_token_by_token(token)

      assert refresh_token_id == refresh_token.id
    end
  end

  describe "get_session_by_id/1" do
    test "gets a session" do
      user = generate(user())
      session = generate(session(user))

      assert {:ok, %Session{id: session_id}} = Kiddo.Accounts.get_session_by_id(session.id)
      assert session_id == session.id
    end
  end

  describe "revoke_session/1" do
    test "revokes a session" do
      user = generate(user())
      session = generate(session(user))

      assert {:ok, %Session{id: session_id, status: :revoked}} =
               Kiddo.Accounts.revoke_session(session)

      assert session_id == session.id
    end
  end

  describe "issue_session_for_user/1" do
    test "issues a session" do
      user = generate(user())

      assert {:ok, %{access_token: access_token, refresh_token: refresh_token}} =
               Kiddo.Accounts.issue_session_for_user(user.id)

      assert is_binary(access_token)
      assert is_binary(refresh_token)
    end
  end

  describe "rotate_session/1" do
    test "rotates a session" do
      user = generate(user())

      assert {:ok, original} = Kiddo.Accounts.issue_session_for_user(user.id)

      assert {:ok, %{refresh_token: replacement_refresh_token}} =
               Kiddo.Accounts.rotate_session(original.refresh_token)

      assert is_binary(replacement_refresh_token)
      assert replacement_refresh_token != original.refresh_token
    end
  end

  describe "find_or_create_user_from_identity/2" do
    test "finds or creates a user through the domain interface" do
      assert {:ok, %User{id: user_id}} =
               Kiddo.Accounts.find_or_create_user_from_identity(
                 "google",
                 %{"sub" => Ecto.UUID.generate()}
               )

      assert is_binary(user_id)
    end
  end

  describe "find_user_identity_by_strategy_and_uid/2" do
    test "finds a user identity through the domain interface" do
      user = generate(user())
      identity = generate(user_identity(user))

      assert {:ok, [%UserIdentity{id: identity_id}]} =
               Kiddo.Accounts.find_user_identity_by_strategy_and_uid(
                 identity.strategy,
                 identity.uid
               )

      assert identity_id == identity.id
    end
  end

  describe "create_verification/3" do
    test "creates a verification" do
      expires_at = DateTime.add(DateTime.utc_now(), 600, :second)

      assert {:ok, %Verification{type: :sms_test, recipient: "+491110001234"}} =
               Kiddo.Accounts.create_verification(
                 :sms_test,
                 "+491110001234",
                 expires_at,
                 context: %{ip_address: Ecto.UUID.generate()}
               )
    end
  end

  describe "get_verification_by_id/1" do
    test "gets a verification" do
      verification = generate(verification())

      assert {:ok, %Verification{id: verification_id}} =
               Kiddo.Accounts.get_verification_by_id(verification.id)

      assert verification_id == verification.id
    end
  end

  describe "set_verification_metadata/2" do
    test "sets verification metadata" do
      verification = generate(verification())

      assert {:ok, %Verification{metadata: %{"provider_reference" => "provider-reference"}}} =
               Kiddo.Accounts.set_verification_metadata(
                 verification,
                 %{"provider_reference" => "provider-reference"}
               )
    end
  end

  describe "record_verification_failed_attempt/1" do
    test "records a failed attempt" do
      verification = generate(verification())

      assert {:ok, %Verification{status: :pending, attempts: 1}} =
               Kiddo.Accounts.record_verification_failed_attempt(verification)
    end
  end

  describe "mark_verification_failed/1" do
    test "marks a verification as failed" do
      verification = generate(verification(attempts: 10))

      assert {:ok, %Verification{status: :failed}} =
               Kiddo.Accounts.mark_verification_failed(verification)
    end
  end

  describe "mark_verification_verified/1" do
    test "marks a verification as verified" do
      verification = generate(verification())

      assert {:ok, %Verification{status: :verified, verified_at: %DateTime{}}} =
               Kiddo.Accounts.mark_verification_verified(verification)
    end
  end

  describe "mark_verification_expired/1" do
    test "marks a verification as expired" do
      verification =
        generate(verification(expires_at: DateTime.add(DateTime.utc_now(), -1, :second)))

      assert {:ok, %Verification{status: :expired}} =
               Kiddo.Accounts.mark_verification_expired(verification)
    end
  end

  describe "destroy_verification/1" do
    test "destroys a verification" do
      verification = generate(verification())

      assert :ok = Kiddo.Accounts.destroy_verification(verification)

      assert {:ok, nil} =
               Ash.get(Verification, verification.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end
  end
end
