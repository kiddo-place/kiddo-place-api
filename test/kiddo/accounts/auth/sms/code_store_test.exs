defmodule Kiddo.Accounts.Auth.SMS.CodeStoreTest do
  use ExUnit.Case, async: false

  alias Kiddo.Accounts.Auth.SMS.CodeStore

  test "stores and consumes a valid code" do
    phone_number = Ecto.UUID.generate()

    assert :ok = CodeStore.put(phone_number, "123456", 60)
    assert {:ok, "123456"} = CodeStore.current_code(phone_number)
    assert :ok = CodeStore.verify(phone_number, "123456")
    assert :error = CodeStore.current_code(phone_number)
  end

  test "rejects an invalid code without consuming the stored code" do
    phone_number = Ecto.UUID.generate()

    assert :ok = CodeStore.put(phone_number, "123456", 60)
    assert {:error, :invalid_code} = CodeStore.verify(phone_number, "000000")
    assert {:ok, "123456"} = CodeStore.current_code(phone_number)
  end

  test "does not return expired codes" do
    phone_number = Ecto.UUID.generate()

    assert :ok = CodeStore.put(phone_number, "123456", -1)
    assert :error = CodeStore.current_code(phone_number)
  end
end
