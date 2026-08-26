defmodule Kiddo.Accounts.Auth.SMS.Bird do
  @moduledoc """
  API Client for Bird SMS Verification.
  """

  @default_base_url "https://eu1.platform.bird.com"

  @spec request_code(String.t()) :: :ok | {:error, term()}
  def request_code(phone_number) do
    config = Application.get_env(:kiddo, :sms_bird, %{})

    body = %{
      "to" => %{"phone_number" => phone_number},
      "options" => %{"code_length" => 6, "channels" => ["sms"]}
    }

    case request(config, :post, "/v1/verify/verifications", body) do
      {:ok, %{status: 200, body: %{"id" => _verification_id}}} ->
        :ok

      {:ok, _response} ->
        {:error, :bird_request_rejected}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec verify_code(String.t(), String.t()) :: :ok | {:error, term()}
  def verify_code(phone_number, code) do
    config = Application.get_env(:kiddo, :sms_bird, %{})
    body = %{"to" => %{"phone_number" => phone_number}, "code" => code}

    case request(config, :post, "/v1/verify/verifications/check", body) do
      {:ok, %{status: 200, body: %{"success" => true}}} ->
        :ok

      {:ok, %{status: 200, body: %{"success" => false}}} ->
        {:error, :invalid_code}

      {:ok, %{status: 404}} ->
        {:error, :invalid_code}

      {:ok, _response} ->
        {:error, :bird_verification_failed}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp request(config, method, path, body) do
    base_url = Map.get(config, :base_url, @default_base_url)
    api_key = Map.fetch!(config, :api_key)

    options =
      [
        base_url: base_url,
        headers: [{"authorization", "Bearer #{api_key}"}],
        json: body
      ]
      |> Keyword.merge(Application.get_env(:kiddo, :sms_bird_req_options, []))

    Req.request(Keyword.put(options, :url, path), method: method)
  end
end
