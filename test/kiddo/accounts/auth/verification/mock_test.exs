defmodule Kiddo.Accounts.Auth.Verification.MockTest do
  use Kiddo.DataCase, async: false

  import Kiddo.Generator

  alias Kiddo.Accounts.Auth.Verification.Mock

  test "generates a valid code" do
    verification = generate(verification(type: :sms_mock))

    assert {:ok, code} = Mock.request_code(verification)
    assert Regex.match?(~r/\A[0-9]{6}\z/, code)
  end

  test "verifies a code from verification metadata" do
    verification = generate(verification(type: :sms_mock, metadata: %{"code" => "123456"}))

    assert :ok = Mock.verify_code(verification, "123456")
    assert {:error, :invalid_code} = Mock.verify_code(verification, "000000")
  end
end
