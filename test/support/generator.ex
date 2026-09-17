defmodule Kiddo.Generator do
  use Ash.Generator

  alias Kiddo.Accounts.{Profile, User}
  alias Kiddo.Places.{DataSource, Place}
  alias Kiddo.Social.{Activity, ActivityEvent, FriendCode, FriendRequest, Friendship}
  alias Kiddo.Events.Event
  alias Kiddo.Apps.RemoteConfig
  alias Kiddo.Notifications.{PushRegistration, Notification, NotificationDelivery}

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
      {User,
       %{
         locale: nil
       }},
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
      {Session,
       %{
         user_id: user.id,
         status: :active,
         revoked_at: nil
       }},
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
         expires_at: DateTime.add(DateTime.utc_now(), 3600, :second),
         consumed_at: nil,
         revoked_at: nil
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
         purpose: "user",
         extra_data: nil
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
         metadata: %{}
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
         kids: []
       }},
      overrides: overrides
    )
  end

  def place(overrides \\ []) do
    seed_generator(
      {Place,
       %{
         name: "Trude-Herr-Park",
         address: %{
           street: "Zwirnerstraße",
           street_number: "16",
           postal_code: "50678",
           city: "Köln",
           country: "Germany"
         },
         latitude: 50.9251,
         longitude: 6.9631,
         status: :published,
         source: nil,
         visibility: :public,
         data_source_id: nil,
         data_source_feature_id: nil,
         author_id: nil
       }},
      overrides: overrides
    )
  end

  def data_source(overrides \\ []) do
    seed_generator(
      {DataSource,
       %{
         name: "Test data source",
         url: "https://raw.githubusercontent.com/kiddo-place/data-sources/main/places.geojson",
         attribution: "Test attribution",
         place_visibility: :all_unlisted,
         processing_status: :pending,
         last_processed_at: nil
       }},
      overrides: overrides
    )
  end

  def activity(user, overrides \\ []) do
    seed_generator(
      {Activity,
       %{
         author_id: user.id,
         place_id: nil,
         kids: [],
         note: nil,
         status: :active,
         endet_at: nil,
         place_snapshot: %{
           id: Ecto.UUID.generate(),
           name: "Trude-Herr-Park",
           address: %{
             street: "Zwirnerstraße",
             street_number: "16",
             postal_code: "50678",
             city: "Köln",
             country: "Germany"
           },
           latitude: 50.9251,
           longitude: 6.9631
         }
       }},
      overrides: overrides
    )
  end

  def activity_event(overrides \\ []) do
    seed_generator(
      {ActivityEvent,
       %{
         kind: :ended,
         author_id: nil,
         activity_id: nil
       }},
      overrides: overrides
    )
  end

  def friend_code(user, overrides \\ []) do
    seed_generator(
      {FriendCode,
       %{
         owner_id: user.id,
         code: "FR1234"
       }},
      overrides: overrides
    )
  end

  def friend_request(sender, recipient, overrides \\ []) do
    seed_generator(
      {FriendRequest,
       %{
         sender_id: sender.id,
         recipient_id: recipient.id,
         status: :pending,
         friendship_id: nil,
         responded_at: nil
       }},
      overrides: overrides
    )
  end

  def friendship(requester, recipient, overrides \\ []) do
    seed_generator(
      {Friendship,
       %{
         requester_id: requester.id,
         recipient_id: recipient.id
       }},
      overrides: overrides
    )
  end

  def event(overrides \\ []) do
    seed_generator(
      {Event,
       %{
         type: "thing.tested",
         aggregate_id: Ecto.UUID.generate(),
         dedupe_key: Ecto.UUID.generate(),
         actor_id: nil,
         payload: %{},
         status: :pending,
         processed_at: nil,
         failed_at: nil,
         last_error: nil
       }},
      overrides: overrides
    )
  end

  def push_registration(user, overrides \\ []) do
    seed_generator(
      {PushRegistration,
       %{
         installation_id: Ecto.UUID.generate(),
         status: :active,
         user_id: user.id,
         platform: :android,
         last_seen_at: DateTime.add(DateTime.utc_now(), -600, :second)
       }},
      overrides: overrides
    )
  end

  def notification(user, overrides \\ []) do
    seed_generator(
      {Notification,
       %{
         title: "Title",
         body: "Body",
         category: nil,
         channel: nil,
         payload: %{},
         link: nil,
         processed_at: nil,
         failed_at: nil,
         last_error: nil,
         recipient_id: user.id,
         event_id: nil,
         dedupe_key: Ecto.UUID.generate()
       }},
      overrides: overrides
    )
  end

  def notification_delivery(notification, push_registration, overrides \\ []) do
    seed_generator(
      {NotificationDelivery,
       %{
         status: :pending,
         dedupe_key: Ecto.UUID.generate(),
         processed_at: nil,
         result: nil,
         failed_at: nil,
         last_error: nil,
         notification_id: notification.id,
         push_registration_id: push_registration.id
       }},
      overrides: overrides
    )
  end

  def remote_config(overrides \\ []) do
    seed_generator(
      {
        RemoteConfig,
        %{
          key: Ecto.UUID.generate(),
          value: %{},
          description: nil
        }
      },
      overrides: overrides
    )
  end
end
