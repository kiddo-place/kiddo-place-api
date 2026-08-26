defmodule Kiddo.Generator do
  use Ash.Generator

  alias Kiddo.Accounts.{Profile, User}

  alias Kiddo.Accounts.Auth.{
    AccessToken,
    RefreshToken,
    Session,
    UserIdentity,
    Verification
  }

  # note for later:
  # learn more here https://ash.hexdocs.pm/test-resources.html

  def user(overrides \\ []) do
    seed_generator(
      {User, %{}},
      overrides: overrides
    )
  end

  def user_identity(user, overrides \\ []) do
    seed_generator(
      {UserIdentity,
       %{
         user_id: user.id,
         strategy: "google",
         uid: Ecto.UUID.generate()
       }},
      overrides: overrides
    )
  end

  def session(user, overrides \\ []) do
    seed_generator(
      {Session, %{user_id: user.id}},
      overrides: overrides
    )
  end

  def refresh_token(user, session, token, overrides \\ []) do
    seed_generator(
      {RefreshToken,
       %{
         token_hash: :crypto.hash(:sha256, token),
         user_id: user.id,
         session_id: session.id,
         expires_at: DateTime.add(DateTime.utc_now(), 3600, :second)
       }},
      overrides: overrides
    )
  end

  def access_token(overrides \\ []) do
    seed_generator(
      {AccessToken,
       %{
         jti: Ecto.UUID.generate(),
         subject: "user?id=#{Ecto.UUID.generate()}",
         session_id: nil,
         expires_at:
           DateTime.utc_now()
           |> DateTime.truncate(:second)
           |> DateTime.add(3600, :second),
         purpose: "user"
       }},
      overrides: overrides
    )
  end

  def verification(overrides \\ []) do
    seed_generator(
      {Verification,
       %{
         type: :sms_test,
         recipient: "+491234567890",
         status: :pending,
         attempts: 0,
         expires_at: DateTime.add(DateTime.utc_now(), 600, :second),
         verified_at: nil,
         provider_reference: nil
       }},
      overrides: overrides
    )
  end

  def profile(user, overrides \\ []) do
    seed_generator(
      {Profile,
       %{
         user_id: user.id,
         display_name: "Batman",
         locale: "en",
         kids: []
       }},
      overrides: overrides
    )
  end
end
