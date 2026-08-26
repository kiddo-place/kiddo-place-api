defmodule Kiddo.Accounts.Auth.UserIdentityTest do
  use Kiddo.DataCase, async: false

  test "returns the same local user for a repeated external identity" do
    user_info = %{"sub" => Ecto.UUID.generate()}

    assert {:ok, first_user} =
             Kiddo.Accounts.find_or_create_user_from_identity("google", user_info)

    assert {:ok, second_user} =
             Kiddo.Accounts.find_or_create_user_from_identity("google", user_info)

    assert second_user.id == first_user.id
  end

  test "finds an identity by strategy and uid" do
    uid = Ecto.UUID.generate()

    assert {:ok, user} =
             Kiddo.Accounts.find_or_create_user_from_identity("google", %{"sub" => uid})

    assert {:ok, [identity]} =
             Kiddo.Accounts.find_user_identity_by_strategy_and_uid("google", uid)

    assert identity.user_id == user.id
  end

  test "returns no identities for an unknown strategy and uid" do
    assert {:ok, []} =
             Kiddo.Accounts.find_user_identity_by_strategy_and_uid(
               "google",
               Ecto.UUID.generate()
             )
  end
end
