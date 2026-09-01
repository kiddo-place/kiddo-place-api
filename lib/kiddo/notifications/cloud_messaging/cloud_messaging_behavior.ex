defmodule Kiddo.Notifications.CloudMessaging.CloudMessagingBehaviour do
  alias Kiddo.Notifications.{Notification, PushRegistration}

  @callback send(Notification.t(), PushRegistration.t()) :: :ok | {:error, term()}
end
