defmodule Kiddo.Accounts.Auth.UserIdentityTest do
  use Kiddo.DataCase, async: false

  import Kiddo.Generator

  alias Kiddo.Accounts.Auth.UserIdentity

  describe "read :find_by_strategy_and_uid" do
    test "returns an existing identity" do
      user = generate(user())
      identity = generate(user_identity(user))

      assert {:ok,
              [
                %UserIdentity{
                  strategy: "google",
                  uid: uid,
                  user_id: user_id
                }
              ]} =
               Ash.Query.for_read(
                 UserIdentity,
                 :find_by_strategy_and_uid,
                 %{strategy: identity.strategy, uid: identity.uid},
                 authorize?: false
               )
               |> Ash.read()

      assert uid == identity.uid
      assert user_id == user.id
    end

    test "returns an empty list when no identity matches" do
      user = generate(user())
      identity = generate(user_identity(user))

      assert {:ok, []} =
               Ash.Query.for_read(
                 UserIdentity,
                 :find_by_strategy_and_uid,
                 %{strategy: identity.strategy, uid: Ecto.UUID.generate()},
                 authorize?: false
               )
               |> Ash.read()
    end
  end
end
