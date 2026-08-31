defmodule Kiddo.Events do
  use Ash.Domain, otp_app: :kiddo, extensions: [AshAdmin.Domain]

  admin do
    show? true
  end

  resources do
    resource Kiddo.Events.Event do
      define :record_event,
        action: :record

      define :get_event,
        action: :read,
        get_by: [:id]
    end
  end
end
