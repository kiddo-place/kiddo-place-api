defmodule Kiddo.Notifications.NotificationDeliveryTest do
  use Kiddo.DataCase, async: false
  use AshOban.Test, repo: Kiddo.Repo

  import Mox
  import Kiddo.Generator

  alias Kiddo.Notifications.{NotificationDelivery, PushRegistration}

  setup :verify_on_exit!

  setup do
    previous_config = Application.get_env(:kiddo, :cloud_messaging)
    Application.put_env(:kiddo, :cloud_messaging, CloudMessagingMock)

    on_exit(fn -> Application.put_env(:kiddo, :cloud_messaging, previous_config) end)
    :ok
  end

  describe "create :create" do
    test "creates and delivers the notification" do
      user = generate(user())
      registration = generate(push_registration(user))
      notification = generate(notification(user))

      expect(CloudMessagingMock, :send, fn sent_notification, sent_registration ->
        assert sent_notification.id == notification.id
        assert sent_registration.id == registration.id
        :ok
      end)

      assert {:ok, delivery} =
               Ash.create(
                 NotificationDelivery,
                 %{
                   notification_id: notification.id,
                   push_registration_id: registration.id
                 },
                 action: :create
               )

      assert_would_schedule(delivery, :process)

      # 2 successful, one for trigger and one fot the actual job
      assert %{success: 2, failure: 0, discard: 0} =
               schedule_and_run_triggers({NotificationDelivery, :process})

      updated_delivery = Ash.reload!(delivery, authorize?: false)
      assert updated_delivery.status == :processed
    end
  end

  describe "update :process" do
    test "marks the delivery as sent when FCM sends successfully" do
      user = generate(user())
      registration = generate(push_registration(user))
      notification = generate(notification(user))
      delivery = generate(notification_delivery(notification, registration))

      expect(CloudMessagingMock, :send, fn sent_notification, sent_registration ->
        assert sent_notification.id == notification.id
        assert sent_registration.id == registration.id
        :ok
      end)

      assert {:ok, %NotificationDelivery{status: :processed}} =
               Ash.update(delivery, %{}, action: :process)

      assert {:ok, processed_delivery} =
               Ash.get(NotificationDelivery, delivery.id, authorize?: false)

      assert processed_delivery.status == :processed
      assert processed_delivery.result == :sent
      assert %DateTime{} = processed_delivery.processed_at
    end

    test "invalidates the registration when FCM rejects it as invalid" do
      user = generate(user())
      registration = generate(push_registration(user))
      notification = generate(notification(user))
      delivery = generate(notification_delivery(notification, registration))

      expect(CloudMessagingMock, :send, fn sent_notification, sent_registration ->
        assert sent_notification.id == notification.id
        assert sent_registration.id == registration.id
        {:error, {:invalid_registration, %{"error" => %{"status" => "UNREGISTERED"}}}}
      end)

      assert {:ok, %NotificationDelivery{status: :processed}} =
               Ash.update(delivery, %{}, action: :process)

      assert {:ok, processed_delivery} =
               Ash.get(NotificationDelivery, delivery.id, authorize?: false)

      assert processed_delivery.status == :processed
      assert processed_delivery.result == :invalidated

      assert {:ok, %PushRegistration{status: :invalid}} =
               Ash.get(PushRegistration, registration.id, authorize?: false)
    end
  end

  describe "update :mark_result_sent" do
    test "sets the result to sent" do
      user = generate(user())
      registration = generate(push_registration(user))
      notification = generate(notification(user))
      delivery = generate(notification_delivery(notification, registration))

      assert {:ok, %NotificationDelivery{result: :sent}} =
               Ash.update(delivery, %{}, action: :mark_result_sent)
    end
  end

  describe "update :mark_result_invalidated" do
    test "sets the result to invalidated" do
      user = generate(user())
      registration = generate(push_registration(user))
      notification = generate(notification(user))
      delivery = generate(notification_delivery(notification, registration))

      assert {:ok, %NotificationDelivery{result: :invalidated}} =
               Ash.update(delivery, %{}, action: :mark_result_invalidated)
    end
  end
end
