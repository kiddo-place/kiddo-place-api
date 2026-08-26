defmodule Kiddo.Accounts.Auth.Verification.BirdTest do
  use ExUnit.Case, async: false

  alias Kiddo.Accounts.Auth.Verification
  alias Kiddo.Accounts.Auth.Verification.Bird

  setup do
    old_config = Application.get_env(:kiddo, :sms_bird)
    old_options = Application.get_env(:kiddo, :sms_bird_req_options)

    Application.put_env(:kiddo, :sms_bird, %{
      api_key: "test-api-key",
      base_url: "https://eu1.platform.bird.com"
    })

    Application.put_env(:kiddo, :sms_bird_req_options, plug: {Req.Test, __MODULE__})

    on_exit(fn ->
      Application.put_env(:kiddo, :sms_bird, old_config)
      Application.put_env(:kiddo, :sms_bird_req_options, old_options)
    end)

    :ok
  end

  test "requests and verifies a code through Bird" do
    Req.Test.stub(__MODULE__, fn conn ->
      case conn.request_path do
        "/v1/verify/verifications" ->
          Req.Test.json(conn, %{"id" => "verification-id"})

        "/v1/verify/verifications/check" ->
          Req.Test.json(conn, %{"success" => true})
      end
    end)

    verification = verification()

    assert {:ok, "verification-id"} = Bird.request_code(verification)
    assert :ok = Bird.verify_code(verification, "123456")
  end

  test "returns invalid_code when Bird rejects verification" do
    Req.Test.stub(__MODULE__, fn conn ->
      Req.Test.json(conn, %{"success" => false})
    end)

    assert {:error, :invalid_code} = Bird.verify_code(verification(), "000000")
  end

  defp verification do
    %Verification{
      id: Ecto.UUID.generate(),
      type: :sms_bird,
      recipient: "+14155552671",
      expires_at: DateTime.add(DateTime.utc_now(), 60, :second)
    }
  end
end
