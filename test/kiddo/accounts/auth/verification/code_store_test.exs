defmodule Kiddo.Accounts.Auth.Verification.CodeStoreTest do
  use ExUnit.Case, async: false

  alias Kiddo.Accounts.Auth.Verification.CodeStore

  test "stores and consumes a valid code" do
    verification_id = Ecto.UUID.generate()
    expires_at = DateTime.add(DateTime.utc_now(), 60, :second)

    assert :ok = CodeStore.put(verification_id, "123456", expires_at)
    assert {:ok, "123456"} = CodeStore.current_code(verification_id)
    assert :ok = CodeStore.verify(verification_id, "123456")
    assert :error = CodeStore.current_code(verification_id)
  end

  test "rejects an invalid code without consuming the stored code" do
    verification_id = Ecto.UUID.generate()
    expires_at = DateTime.add(DateTime.utc_now(), 60, :second)

    assert :ok = CodeStore.put(verification_id, "123456", expires_at)
    assert {:error, :invalid_code} = CodeStore.verify(verification_id, "000000")
    assert {:ok, "123456"} = CodeStore.current_code(verification_id)
  end

  test "does not return expired codes" do
    verification_id = Ecto.UUID.generate()
    expires_at = DateTime.add(DateTime.utc_now(), -1, :second)

    assert :ok = CodeStore.put(verification_id, "123456", expires_at)
    assert :error = CodeStore.current_code(verification_id)
  end
end
