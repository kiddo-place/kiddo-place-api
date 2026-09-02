defmodule Kiddo.Notifications.NotificationTest do
  use Kiddo.DataCase, async: true
  use AshOban.Test, repo: Kiddo.Repo

  import Kiddo.Generator

  alias Kiddo.Notifications.{Notification, NotificationDelivery}

  describe "create :create" do
    test "generates a dedupe key when one is not provided" do
      user = generate(user())

      assert {:ok, %Notification{dedupe_key: dedupe_key}} =
               Ash.create(
                 Notification,
                 %{title: "Hello", body: "World", recipient_id: user.id},
                 action: :create
               )

      assert {:ok, _uuid} = Ecto.UUID.cast(dedupe_key)
    end

    test "returns the existing notification without overwriting it on a duplicate" do
      recipient = generate(user())
      dedupe_key = "notification:duplicate"

      assert {:ok, %Notification{title: "First title"}} =
               Ash.create(
                 Notification,
                 %{
                   title: "First title",
                   body: "First body",
                   dedupe_key: dedupe_key,
                   recipient_id: recipient.id
                 },
                 action: :create
               )

      assert {:ok, %Notification{title: "First title", body: "First body"}} =
               Ash.create(
                 Notification,
                 %{
                   title: "Second title",
                   body: "Second body",
                   dedupe_key: dedupe_key,
                   recipient_id: recipient.id
                 },
                 action: :create
               )
    end

    test "runs the process action" do
      user = generate(user())

      assert {:ok, %Notification{status: :pending} = notification} =
               Ash.create(
                 Notification,
                 %{title: "Hello", body: "World", recipient_id: user.id},
                 action: :create
               )

      assert_would_schedule(notification, :process)

      # 2 successful, one for trigger and one fot the actual job
      assert %{success: 2, failure: 0, discard: 0, cancelled: 0} =
               schedule_and_run_triggers({Notification, :process})

      updated_notification = Ash.reload!(notification, authorize?: false)
      assert updated_notification.status == :processed
    end
  end

  describe "update :process" do
    test "creates deliveries for each active push registration" do
      recipient = generate(user())
      active_registration = generate(push_registration(recipient))
      another_active_registration = generate(push_registration(recipient))
      _invalid_registration = generate(push_registration(recipient, status: :invalid))
      other_user = generate(user())
      _other_registration = generate(push_registration(other_user))

      notification = generate(notification(recipient))

      assert {:ok, _} =
               Ash.update(notification, %{}, action: :process)

      assert {:ok, [first_delivery, another_delivery] = deliveries} =
               Ash.read(NotificationDelivery)

      assert first_delivery.push_registration_id == active_registration.id
      assert first_delivery.notification_id == notification.id
      assert another_delivery.push_registration_id == another_active_registration.id
      assert another_delivery.notification_id == notification.id
      assert length(deliveries) == 2
    end

    test "sets a predictable dedupe key on the delivery" do
      recipient = generate(user())
      registration = generate(push_registration(recipient))
      notification = generate(notification(recipient))

      assert {:ok, _} =
               Ash.update(notification, %{}, action: :process)

      assert {:ok, [delivery]} =
               Ash.read(NotificationDelivery)

      assert delivery.dedupe_key == "#{notification.dedupe_key}:#{registration.id}"
    end
  end
end
