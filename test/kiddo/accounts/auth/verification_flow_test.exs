defmodule Kiddo.Accounts.Auth.VerificationFlowTest do
  use Kiddo.DataCase, async: false

  import Kiddo.AuthTestHelpers

  alias Kiddo.Accounts.Auth.Verification
  alias Kiddo.Accounts.Auth.VerificationProvider
  alias Kiddo.Accounts.Auth

  @test_recipient "+491234567890"
  @real_recipient "+491637431993"

  test "creates a pending verification with a development provider" do
    assert {:ok, verification} = Auth.request_verification(@test_recipient, test_ip_address())

    assert verification.type == :sms_test
    assert verification.recipient == @test_recipient
    assert verification.status == :pending
    assert verification.attempts == 0
    assert DateTime.diff(verification.expires_at, DateTime.utc_now()) in 599..600

    assert :error = Verification.CodeStore.current_code(verification.id)
  end

  test "exchanges a verified code and consumes the verification" do
    assert {:ok, verification} = Auth.request_verification(@test_recipient, test_ip_address())
    assert {:ok, token_pair} = Auth.exchange_verification_code(verification.id, "123456")
    assert is_binary(token_pair.access_token)

    assert {:ok, verified} = Ash.get(Verification, verification.id, domain: Kiddo.Accounts)
    assert verified.status == :verified
    assert %DateTime{} = verified.verified_at

    assert {:error, :invalid_code} =
             Auth.exchange_verification_code(verification.id, "123456")
  end

  test "counts invalid codes and permanently fails after ten attempts" do
    assert {:ok, verification} = Auth.request_verification(@test_recipient, test_ip_address())

    for _attempt <- 1..9 do
      assert {:error, :invalid_code} =
               Auth.exchange_verification_code(verification.id, "000000")
    end

    assert {:ok, pending} = Ash.get(Verification, verification.id, domain: Kiddo.Accounts)
    assert pending.status == :pending
    assert pending.attempts == 9

    assert {:error, :invalid_code} =
             Auth.exchange_verification_code(verification.id, "000000")

    assert {:ok, failed} = Ash.get(Verification, verification.id, domain: Kiddo.Accounts)
    assert failed.status == :failed
    assert failed.attempts == 10
  end

  test "rejects an expired verification before checking the provider" do
    assert {:ok, verification} =
             Ash.create(
               Verification,
               %{
                 type: :sms_test,
                 recipient: @test_recipient,
                 expires_at: DateTime.add(DateTime.utc_now(), -1, :second)
               },
               action: :create,
               domain: Kiddo.Accounts,
               authorize?: false
             )

    assert {:error, :expired} =
             Auth.exchange_verification_code(verification.id, "123456")

    assert {:ok, expired} = Ash.get(Verification, verification.id, domain: Kiddo.Accounts)
    assert expired.status == :expired
    assert expired.attempts == 0
  end

  test "returns an invalid code error for an unknown verification" do
    assert {:error, :invalid_code} =
             Auth.exchange_verification_code(Ecto.UUID.generate(), "123456")
  end

  test "uses the development code store for non-test recipients" do
    old_recipients = Application.get_env(:kiddo, :verification_test_recipients)

    on_exit(fn -> Application.put_env(:kiddo, :verification_test_recipients, old_recipients) end)
    Application.put_env(:kiddo, :verification_test_recipients, %{})

    assert {:ok, verification} = Auth.request_verification(@real_recipient, test_ip_address())
    assert verification.type == :sms_code_store
    assert {:ok, code} = Verification.CodeStore.current_code(verification.id)
    assert VerificationProvider.development?()
    assert {:ok, token_pair} = Auth.exchange_verification_code(verification.id, code)
    assert is_binary(token_pair.access_token)
  end

  test "uses Bird and stores the provider reference in production" do
    old_mode = Application.get_env(:kiddo, :verification_mode)
    old_recipients = Application.get_env(:kiddo, :verification_test_recipients)
    old_bird = Application.get_env(:kiddo, :sms_bird)
    old_req_options = Application.get_env(:kiddo, :sms_bird_req_options)

    on_exit(fn ->
      Application.put_env(:kiddo, :verification_mode, old_mode)
      Application.put_env(:kiddo, :verification_test_recipients, old_recipients)
      Application.put_env(:kiddo, :sms_bird, old_bird)
      Application.put_env(:kiddo, :sms_bird_req_options, old_req_options)
    end)

    Application.put_env(:kiddo, :verification_mode, :production)
    Application.put_env(:kiddo, :verification_test_recipients, %{})

    Application.put_env(:kiddo, :sms_bird, %{
      api_key: "test-api-key",
      base_url: "https://eu1.platform.bird.com"
    })

    Application.put_env(:kiddo, :sms_bird_req_options, plug: {Req.Test, __MODULE__})

    Req.Test.stub(__MODULE__, fn conn ->
      case conn.request_path do
        "/v1/verify/verifications" ->
          Req.Test.json(conn, %{"id" => "bird-verification-id"})

        "/v1/verify/verifications/check" ->
          Req.Test.json(conn, %{"success" => true})
      end
    end)

    assert {:ok, verification} = Auth.request_verification(@real_recipient, test_ip_address())
    assert verification.type == :sms_bird
    assert verification.provider_reference == "bird-verification-id"
  end
end
