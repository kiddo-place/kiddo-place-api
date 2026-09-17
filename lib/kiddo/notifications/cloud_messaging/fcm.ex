defmodule Kiddo.Notifications.CloudMessaging.FCM do
  @moduledoc """
  Client for the Firebase Cloud Messaging HTTP v1 API.
  """

  @behaviour Kiddo.Notifications.CloudMessaging.CloudMessagingBehaviour

  alias Kiddo.Notifications.{Notification, PushRegistration}

  require Logger

  @default_base_url "https://fcm.googleapis.com"

  @impl Kiddo.Notifications.CloudMessaging.CloudMessagingBehaviour
  def send(%Notification{} = notification, %PushRegistration{} = push_registration) do
    config = config()

    if config.enabled? do
      with {:ok, project_id} <- required_config(config, :project_id),
           {:ok, access_token} <- access_token(config),
           {:ok, response} <-
             send_request(config, project_id, access_token, notification, push_registration) do
        handle_response(response)
      end
    else
      Logger.info("FCM disabled. Did not sent Push Notification:", %{
        notification: notification,
        push_registration: push_registration
      })

      :ok
    end
  end

  defp config do
    config = Application.get_env(:kiddo, :fcm, []) |> Map.new()

    %{
      enabled?: Map.get(config, :enabled?, true),
      project_id: Map.get(config, :project_id),
      token_provider: Map.get(config, :token_provider, fn -> Goth.fetch(Kiddo.Goth) end),
      base_url: Map.get(config, :base_url, @default_base_url),
      req_options: Map.get(config, :req_options, [])
    }
  end

  defp required_config(config, key) do
    case Map.get(config, key) do
      value when is_binary(value) and value != "" -> {:ok, value}
      _ -> {:error, {:missing_fcm_configuration, key}}
    end
  end

  defp access_token(config) do
    case config.token_provider.() do
      {:ok, %Goth.Token{token: token}} when is_binary(token) and token != "" ->
        {:ok, token}

      {:ok, _token} ->
        {:error, :invalid_fcm_access_token}

      {:error, reason} ->
        {:error, {:fcm_authentication_failed, reason}}
    end
  end

  defp send_request(config, project_id, access_token, notification, push_registration) do
    body = %{
      "message" => %{
        "fid" => push_registration.installation_id,
        "notification" => %{
          "title" => notification.title,
          "body" => notification.body
        },
        "data" => stringify_data(notification.payload)
      }
    }

    request(
      config,
      :post,
      "/v1/projects/#{project_id}/messages:send",
      headers: [{"authorization", "Bearer #{access_token}"}],
      json: body
    )
  end

  defp request(config, method, url, options) do
    request_options =
      [base_url: config.base_url]
      |> Keyword.merge(config.req_options)
      |> Keyword.merge(options)
      |> Keyword.put(:url, url)

    case Req.request(request_options, method: method) do
      {:ok, response} -> {:ok, response}
      {:error, reason} -> {:error, {:fcm_request_failed, reason}}
    end
  end

  defp handle_response(%{status: status}) when status in 200..299, do: :ok

  defp handle_response(%{status: status, body: body}) do
    # Logger.warning("FCM message rejected (status=#{status}): #{inspect(body, limit: :infinity)}")

    if invalid_registration?(body) do
      {:error, {:invalid_registration, body}}
    else
      {:error, {:fcm_rejected, status, body}}
    end
  end

  defp invalid_registration?(%{"error" => %{"status" => "UNREGISTERED"}}), do: true

  defp invalid_registration?(%{"error" => %{"details" => details}}) when is_list(details) do
    Enum.any?(details, fn
      %{"errorCode" => "UNREGISTERED"} -> true
      _detail -> false
    end)
  end

  defp invalid_registration?(_body), do: false

  defp stringify_data(data) when is_map(data) do
    # FCM's data attribute is not just any JSON, it only allows strings and nothing like numbers or booleans
    Map.new(data, fn {key, value} -> {to_string(key), stringify_data_value(value)} end)
  end

  defp stringify_data_value(value) when is_binary(value), do: value
  defp stringify_data_value(value) when is_boolean(value), do: to_string(value)
  defp stringify_data_value(value) when is_number(value), do: to_string(value)
  defp stringify_data_value(nil), do: ""

  defp stringify_data_value(value) do
    case Jason.encode(value) do
      {:ok, encoded} -> encoded
      {:error, _reason} -> inspect(value)
    end
  end
end
