defmodule Kiddo.Notifications.PushRegistrationTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Notifications.PushRegistration

  describe "create :create" do
    test "created a new registration for the user" do
      user = generate(user())
      generate(profile(user))

      assert {:ok,
              %PushRegistration{
                installation_id: "abc",
                token: "def",
                platform: :android,
                status: :active
              } =
                push_reg} =
               Ash.create(
                 PushRegistration,
                 %{installation_id: "abc", token: "def", platform: :android},
                 action: :create,
                 actor: user
               )

      assert push_reg.user_id == user.id
      assert %DateTime{} = push_reg.last_seen_at
      assert %DateTime{} = push_reg.created_at
      assert %DateTime{} = push_reg.updated_at
    end

    test "updates an existing registration for the user" do
      user = generate(user())
      generate(profile(user))
      push_reg = generate(push_registration(user, installation_id: "abc", token: "def"))

      assert {:ok,
              %PushRegistration{
                installation_id: "abc",
                token: "xyz",
                platform: :android,
                status: :active
              } =
                updated_push_reg} =
               Ash.create(
                 PushRegistration,
                 %{installation_id: "abc", token: "xyz", platform: :android},
                 action: :create,
                 actor: user
               )

      assert updated_push_reg.user_id == user.id
      assert updated_push_reg.last_seen_at != push_reg.last_seen_at
    end

    test "requires a profile" do
      user = generate(user())

      assert {:error, %Ash.Error.Forbidden{errors: [%Kiddo.Accounts.Errors.ProfileRequired{}]}} =
               Ash.create(
                 PushRegistration,
                 %{installation_id: "abc", token: "xyz", platform: :android},
                 action: :create,
                 actor: user
               )
    end
  end

  describe "update :invalidate" do
    test "marks a push registration as invalid" do
      user = generate(user())
      push_reg = generate(push_registration(user, installation_id: "abc", token: "def"))

      assert {:ok, %PushRegistration{status: :invalid}} =
               Ash.update(push_reg, %{}, action: :invalidate)
    end
  end

  describe "read :read" do
    test "returns the push registration" do
      user = generate(user())
      generate(profile(user))
      push_reg = generate(push_registration(user, installation_id: "abc", token: "def"))
      push_reg_id = push_reg.id

      assert {:ok, [%PushRegistration{id: ^push_reg_id}]} =
               Ash.read(PushRegistration, actor: user)
    end
  end
end
