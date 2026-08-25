defmodule Kiddo.Accounts.SmsAuthenticationTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Accounts.{SMS, UserIdentity}

  @test_phone "+491234567890"

  test "accepts only E.164 phone numbers" do
    assert SMS.Authentication.valid_phone_number?("+14155552671")
    assert SMS.Authentication.valid_phone_number?("+31623456789")

    refute SMS.Authentication.valid_phone_number?("4155552671")
    refute SMS.Authentication.valid_phone_number?("+1 4155552671")
    refute SMS.Authentication.valid_phone_number?("+0123456789")
    refute SMS.Authentication.valid_phone_number?("+1234567890123456")
  end

  test "static test numbers use their configured code" do
    assert :ok = SMS.Authentication.request_code(@test_phone)
    assert :error = SMS.CodeStore.current_code(@test_phone)
    assert {:error, :invalid_code} = SMS.CodeStore.verify(@test_phone, "000000")

    assert {:ok, _user} =
             SMS.Authentication.verify_code(@test_phone, "123456")
  end

  test "development generates a six digit code in memory" do
    phone_number = "+14155552671"

    assert :ok = SMS.Authentication.request_code(phone_number)
    assert {:ok, code} = SMS.CodeStore.current_code(phone_number)
    assert SMS.Authentication.valid_code?(code)
  end

  test "a verified new test number creates a user identity" do
    assert :ok = SMS.Authentication.request_code(@test_phone)

    assert {:ok, user} =
             SMS.Authentication.verify_code(@test_phone, "123456")

    assert user.id

    assert {:ok, [%UserIdentity{strategy: "sms", uid: @test_phone, user_id: user_id}]} =
             Ash.read(UserIdentity, context: %{private: %{ash_authentication?: true}})

    assert user_id == user.id
  end

  test "a second verification signs in the existing phone account" do
    params = %{phone_number: @test_phone, code: "123456"}

    assert :ok = SMS.Authentication.request_code(params.phone_number)
    assert {:ok, first_user} = SMS.Authentication.verify_code(params.phone_number, params.code)

    assert :ok = SMS.Authentication.request_code(params.phone_number)
    assert {:ok, second_user} = SMS.Authentication.verify_code(params.phone_number, params.code)

    assert second_user.id == first_user.id
  end

  test "production uses Bird Verify and then creates the user" do
    phone_number = "+14155552672"

    # save previous config...
    old_mode = Application.get_env(:kiddo, :sms_mode)
    old_bird = Application.get_env(:kiddo, :sms_bird)
    old_req_options = Application.get_env(:kiddo, :sms_bird_req_options)

    # ...and restore old config when test exists
    on_exit(fn ->
      Application.put_env(:kiddo, :sms_mode, old_mode)
      Application.put_env(:kiddo, :sms_bird, old_bird)
      Application.put_env(:kiddo, :sms_bird_req_options, old_req_options)
    end)

    # then change the app config
    Application.put_env(:kiddo, :sms_mode, :production)

    Application.put_env(:kiddo, :sms_bird, %{
      api_key: "test-api-key",
      base_url: "https://eu1.platform.bird.com"
    })

    Application.put_env(:kiddo, :sms_bird_req_options, plug: {Req.Test, Kiddo.Accounts.SMS.Bird})

    Req.Test.stub(Kiddo.Accounts.SMS.Bird, fn conn ->
      case conn.request_path do
        "/v1/verify/verifications" ->
          conn
          |> Plug.Conn.put_status(200)
          |> Req.Test.json(%{"id" => "vrf_test"})

        "/v1/verify/verifications/check" ->
          Req.Test.json(conn, %{"success" => true})
      end
    end)

    assert :ok = SMS.Authentication.request_code(phone_number)

    assert {:ok, user} =
             SMS.Authentication.verify_code(phone_number, "000000")

    assert user.id
  end
end
