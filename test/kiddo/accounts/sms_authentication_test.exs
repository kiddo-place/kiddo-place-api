defmodule Kiddo.Accounts.SmsAuthenticationTest do
  use Kiddo.DataCase, async: false

  alias AshAuthentication.{Info, Strategy}
  alias Kiddo.Accounts.{PhoneAccount, Sms, User}

  @test_phone "+491234567890"

  test "accepts only E.164 phone numbers" do
    assert Sms.Authentication.valid_phone_number?("+14155552671")
    assert Sms.Authentication.valid_phone_number?("+31623456789")

    refute Sms.Authentication.valid_phone_number?("4155552671")
    refute Sms.Authentication.valid_phone_number?("+1 4155552671")
    refute Sms.Authentication.valid_phone_number?("+0123456789")
    refute Sms.Authentication.valid_phone_number?("+1234567890123456")
  end

  test "static test numbers use their configured code" do
    assert :ok = Sms.Authentication.request_code(@test_phone)
    assert :error = Sms.CodeStore.current_code(@test_phone)
    assert {:error, :invalid_code} = Sms.CodeStore.verify(@test_phone, "000000")

    assert {:ok, _user} =
             Sms.Authentication.verify_code(@test_phone, "123456")
  end

  test "development generates a six digit code in memory" do
    phone_number = "+14155552671"

    assert :ok = Sms.Authentication.request_code(phone_number)
    assert {:ok, code} = Sms.CodeStore.current_code(phone_number)
    assert Sms.Authentication.valid_code?(code)
  end

  test "a verified new test number creates a user and phone account" do
    strategy = Info.strategy!(User, :sms)

    assert :ok = Strategy.action(strategy, :request, %{"phone_number" => @test_phone})

    assert {:ok, user} =
             Strategy.action(strategy, :verify, %{
               "phone_number" => @test_phone,
               "code" => "123456"
             })

    assert user.id
    assert is_binary(user.__metadata__.token)

    assert {:ok, [%PhoneAccount{user_id: user_id}]} =
             Ash.read(PhoneAccount, context: %{private: %{ash_authentication?: true}})

    assert user_id == user.id
  end

  test "a second verification signs in the existing phone account" do
    strategy = Info.strategy!(User, :sms)
    params = %{"phone_number" => @test_phone, "code" => "123456"}

    assert :ok = Strategy.action(strategy, :request, Map.delete(params, "code"))
    assert {:ok, first_user} = Strategy.action(strategy, :verify, params)

    assert :ok = Strategy.action(strategy, :request, Map.delete(params, "code"))
    assert {:ok, second_user} = Strategy.action(strategy, :verify, params)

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

    Application.put_env(:kiddo, :sms_bird_req_options, plug: {Req.Test, Kiddo.Accounts.Sms.Bird})

    Req.Test.stub(Kiddo.Accounts.Sms.Bird, fn conn ->
      case conn.request_path do
        "/v1/verify/verifications" ->
          conn
          |> Plug.Conn.put_status(200)
          |> Req.Test.json(%{"id" => "vrf_test"})

        "/v1/verify/verifications/check" ->
          Req.Test.json(conn, %{"success" => true})
      end
    end)

    strategy = Info.strategy!(User, :sms)
    assert :ok = Strategy.action(strategy, :request, %{"phone_number" => phone_number})

    assert {:ok, user} =
             Strategy.action(strategy, :verify, %{
               "phone_number" => phone_number,
               "code" => "000000"
             })

    assert is_binary(user.__metadata__.token)
  end
end
