defmodule Kiddo.Accounts.Auth.AccessTokenTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.Auth.AccessToken

  describe "read :read" do
    test "returns access tokens" do
      access_token = generate(access_token())

      assert {:ok, [%AccessToken{jti: jti, purpose: "user"}]} =
               AccessToken
               |> Ash.Query.for_read(:read, %{}, authorize?: false)
               |> Ash.read()

      assert jti == access_token.jti
    end
  end

  describe "read :expired" do
    test "returns expired access tokens" do
      expired_at =
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.add(-1, :second)

      access_token = generate(access_token(expires_at: expired_at))
      generate(access_token())

      assert {:ok, [%AccessToken{jti: jti, expires_at: expires_at}]} =
               AccessToken
               |> Ash.Query.for_read(:expired, %{}, authorize?: false)
               |> Ash.read()

      assert jti == access_token.jti
      assert DateTime.compare(expires_at, DateTime.utc_now()) == :lt
    end
  end

  describe "read :get_token" do
    test "returns an access token by its JTI" do
      access_token = generate(access_token())

      assert {:ok, [%AccessToken{jti: jti, purpose: "user"}]} =
               AccessToken
               |> Ash.Query.for_read(
                 :get_token,
                 %{jti: access_token.jti},
                 authorize?: false
               )
               |> Ash.read()

      assert jti == access_token.jti
    end

    test "returns an access token by its raw token" do
      user = generate(user())
      assert {:ok, token, %{"jti" => jti}} = AshAuthentication.Jwt.token_for_user(user)

      assert {:ok, [%AccessToken{jti: ^jti, purpose: "user"}]} =
               AccessToken
               |> Ash.Query.for_read(:get_token, %{token: token}, authorize?: false)
               |> Ash.read()
    end

    test "returns no access token for an expired token" do
      access_token =
        generate(
          access_token(
            expires_at:
              DateTime.utc_now()
              |> DateTime.truncate(:second)
              |> DateTime.add(-1, :second)
          )
        )

      assert {:ok, []} =
               AccessToken
               |> Ash.Query.for_read(:get_token, %{jti: access_token.jti}, authorize?: false)
               |> Ash.read()
    end
  end

  describe "action :revoked?" do
    test "returns whether an access token's JTI is revoked" do
      access_token = generate(access_token())

      assert {:ok, false} =
               AccessToken
               |> Ash.ActionInput.for_action(
                 :revoked?,
                 %{jti: access_token.jti},
                 authorize?: false
               )
               |> Ash.run_action()

      assert {:ok, %AccessToken{purpose: "revocation"}} =
               Ash.create(
                 AccessToken,
                 %{jti: access_token.jti, subject: access_token.subject},
                 action: :revoke_jti,
                 authorize?: false,
                 upsert?: true
               )

      assert {:ok, true} =
               AccessToken
               |> Ash.ActionInput.for_action(
                 :revoked?,
                 %{jti: access_token.jti},
                 authorize?: false
               )
               |> Ash.run_action()
    end
  end

  describe "create :revoke_token" do
    test "stores a revocation record for a token" do
      user = generate(user())

      assert {:ok, token, %{"jti" => jti, "sub" => subject}} =
               AshAuthentication.Jwt.token_for_user(user)

      assert {:ok, %AccessToken{jti: ^jti, subject: ^subject, purpose: "revocation"}} =
               Ash.create(
                 AccessToken,
                 %{token: token},
                 action: :revoke_token,
                 authorize?: false,
                 upsert?: true
               )
    end
  end

  describe "create :revoke_jti" do
    test "stores a revocation record for a JTI" do
      jti = Ecto.UUID.generate()
      subject = "user?id=#{Ecto.UUID.generate()}"

      assert {:ok,
              %AccessToken{
                jti: ^jti,
                subject: ^subject,
                purpose: "revocation",
                expires_at: expires_at
              }} =
               Ash.create(
                 AccessToken,
                 %{jti: jti, subject: subject},
                 action: :revoke_jti,
                 authorize?: false
               )

      assert %DateTime{} = expires_at
    end
  end

  describe "create :store_token" do
    test "stores a token for a purpose" do
      user = generate(user())
      session = generate(session(user))
      session_id = session.id

      assert {:ok, token, %{"jti" => jti, "sub" => subject}} =
               AshAuthentication.Jwt.token_for_user(user, %{"sid" => session_id})

      assert {:ok,
              %AccessToken{
                jti: ^jti,
                subject: ^subject,
                session_id: ^session_id,
                purpose: "test"
              }} =
               Ash.create(
                 AccessToken,
                 %{token: token, purpose: "test"},
                 action: :store_token,
                 authorize?: false,
                 upsert?: true
               )
    end
  end

  describe "destroy :expunge_expired" do
    test "deletes expired access tokens" do
      access_token =
        generate(
          access_token(
            expires_at:
              DateTime.utc_now()
              |> DateTime.truncate(:second)
              |> DateTime.add(-1, :second)
          )
        )

      assert :ok = Ash.destroy(access_token, action: :expunge_expired, authorize?: false)

      assert {:ok, nil} =
               Ash.get(AccessToken, access_token.jti,
                 authorize?: false,
                 not_found_error?: false
               )
    end
  end

  describe "update :revoke_all_stored_for_subject" do
    test "revokes all stored access tokens for a subject" do
      subject = "user?id=#{Ecto.UUID.generate()}"
      access_token = generate(access_token(subject: subject))
      other_access_token = generate(access_token(subject: "user?id=#{Ecto.UUID.generate()}"))

      assert %{status: :success} =
               AccessToken
               |> Ash.Query.new()
               |> Ash.bulk_update(
                 :revoke_all_stored_for_subject,
                 %{subject: subject},
                 authorize?: false
               )

      assert {:ok, access_tokens} = Ash.read(AccessToken, action: :read, authorize?: false)

      assert Enum.any?(
               access_tokens,
               &(&1.jti == access_token.jti and &1.purpose == "revocation")
             )

      assert Enum.any?(
               access_tokens,
               &(&1.jti == other_access_token.jti and &1.purpose == "user")
             )
    end
  end

  describe "update :revoke" do
    test "revokes a user access token" do
      access_token = generate(access_token())

      assert {:ok, %AccessToken{jti: jti, purpose: "revocation"}} =
               Ash.update(access_token, %{}, action: :revoke, authorize?: false)

      assert jti == access_token.jti
    end
  end
end
