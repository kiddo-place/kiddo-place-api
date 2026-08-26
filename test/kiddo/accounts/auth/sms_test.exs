defmodule Kiddo.Accounts.Auth.SMSTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Accounts.Auth.SMS

  @test_phone "+491234567890"

  test "accepts only E.164 phone numbers" do
    assert SMS.valid_phone_number?("+14155552671")
    assert SMS.valid_phone_number?("+31623456789")

    refute SMS.valid_phone_number?("4155552671")
    refute SMS.valid_phone_number?("+1 4155552671")
    refute SMS.valid_phone_number?("+0123456789")
    refute SMS.valid_phone_number?("+1234567890123456")
  end

  test "exposes configured development test numbers" do
    assert SMS.development?()
    assert SMS.test_number?(@test_phone)
    assert SMS.test_code(@test_phone) == "123456"
    refute SMS.test_number?("+14155552671")
  end

  test "verifies a configured test number" do
    assert :ok = SMS.request_code(@test_phone)
    assert :ok = SMS.verify_code(@test_phone, "123456")
  end

  test "rejects an invalid configured code" do
    assert {:error, :invalid_code} = SMS.verify_code(@test_phone, "000000")
  end

  test "rejects invalid phone numbers and codes" do
    assert {:error, :invalid_phone_number} = SMS.verify_code("4155552671", "123456")
    assert {:error, :invalid_code} = SMS.verify_code(@test_phone, "12345")
  end

  test "production uses Bird Verify and then creates the user" do
    phone_number = "+14155552672"

    old_mode = Application.get_env(:kiddo, :sms_mode)
    old_bird = Application.get_env(:kiddo, :sms_bird)
    old_req_options = Application.get_env(:kiddo, :sms_bird_req_options)

    on_exit(fn ->
      Application.put_env(:kiddo, :sms_mode, old_mode)
      Application.put_env(:kiddo, :sms_bird, old_bird)
      Application.put_env(:kiddo, :sms_bird_req_options, old_req_options)
    end)

    Application.put_env(:kiddo, :sms_mode, :production)

    Application.put_env(:kiddo, :sms_bird, %{
      api_key: "test-api-key",
      base_url: "https://eu1.platform.bird.com"
    })

    Application.put_env(
      :kiddo,
      :sms_bird_req_options,
      plug: {Req.Test, Kiddo.Accounts.Auth.SMS.Bird}
    )

    Req.Test.stub(Kiddo.Accounts.Auth.SMS.Bird, fn conn ->
      case conn.request_path do
        "/v1/verify/verifications" ->
          conn
          |> Plug.Conn.put_status(200)
          |> Req.Test.json(%{"id" => "vrf_test"})

        "/v1/verify/verifications/check" ->
          Req.Test.json(conn, %{"success" => true})
      end
    end)

    assert :ok = SMS.request_code(phone_number)
    assert :ok = SMS.verify_code(phone_number, "000000")
  end
end
