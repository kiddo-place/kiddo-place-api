defmodule Kiddo.Accounts.Auth.VerificationProviderTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Accounts.Auth.{Verification, VerificationProvider}

  @test_recipient "+491110001234"

  test "accepts only E.164 recipients" do
    assert VerificationProvider.valid_recipient?("+14155552671")
    assert VerificationProvider.valid_recipient?("+31623456789")

    refute VerificationProvider.valid_recipient?("4155552671")
    refute VerificationProvider.valid_recipient?("+1 4155552671")
    refute VerificationProvider.valid_recipient?("+0123456789")
    refute VerificationProvider.valid_recipient?("+1234567890123456")
  end

  test "exposes configured development test recipients" do
    assert VerificationProvider.development?()
    assert VerificationProvider.test_recipient?(@test_recipient)
    assert VerificationProvider.test_code(@test_recipient) == "937283"
    refute VerificationProvider.test_recipient?("+14155552671")
  end

  test "verifies a configured test recipient" do
    verification = verification(:sms_test, @test_recipient)

    assert {:ok, %{}} = VerificationProvider.request(verification)
    assert :ok = VerificationProvider.verify(verification, "937283")
  end

  test "rejects an invalid configured code" do
    verification = verification(:sms_test, @test_recipient)

    assert {:error, :invalid_code} = VerificationProvider.verify(verification, "000000")
  end

  test "rejects invalid recipients and codes" do
    verification = verification(:sms_test, @test_recipient)

    assert {:error, :invalid_code} = VerificationProvider.verify(verification, "12345")
  end

  defp verification(type, recipient) do
    %Verification{
      id: Ecto.UUID.generate(),
      type: type,
      recipient: recipient,
      expires_at: DateTime.add(DateTime.utc_now(), 60, :second)
    }
  end
end
