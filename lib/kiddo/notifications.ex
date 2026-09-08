defmodule Kiddo.Notifications do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain, AshJsonApi.Domain]

  admin do
    show? true
  end

  json_api do
    error_handler {Kiddo.JsonApiErrorHandler, :handle_error, []}

    routes do
      base_route "/push_registrations", Kiddo.Notifications.PushRegistration do
        post :create
        delete :destroy, route: "/:installation_id", read_action: :by_installation_id
      end

      base_route "/notifications", Kiddo.Notifications.Notification do
        index :read
        get :read
      end
    end
  end

  resources do
    resource Kiddo.Notifications.PushRegistration
    resource Kiddo.Notifications.Notification
    resource Kiddo.Notifications.NotificationDelivery
  end

  def create_many(notifications_attributes, scope) do
    errors =
      Enum.reduce(notifications_attributes, [], fn attributes, errors ->
        case Ash.create(Kiddo.Notifications.Notification, attributes,
               action: :create,
               scope: scope
             ) do
          {:ok, _delivery} ->
            errors

          {:error, error} ->
            [error | errors]
        end
      end)

    case errors do
      [] -> :ok
      errors -> {:error, {:some_failed, Enum.reverse(errors)}}
    end
  end

  def send_push_notification(
        %Kiddo.Notifications.Notification{} = notification,
        %Kiddo.Notifications.PushRegistration{} = push_registration
      ) do
    cloud_messaging_impl().send(notification, push_registration)
  end

  defp cloud_messaging_impl() do
    Application.get_env(:kiddo, :cloud_messaging, Kiddo.Notifications.CloudMessaging.FCM)
  end
end
