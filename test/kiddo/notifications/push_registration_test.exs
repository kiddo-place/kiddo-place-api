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
                platform: :android,
                status: :active
              } =
                push_reg} =
               Ash.create(
                 PushRegistration,
                 %{installation_id: "abc", platform: :android},
                 action: :create,
                 actor: user
               )

      assert push_reg.user_id == user.id
      assert %DateTime{} = push_reg.last_seen_at
      assert %DateTime{} = push_reg.created_at
      assert %DateTime{} = push_reg.updated_at
    end

    test "updates the registration with the same installation_id" do
      user = generate(user())
      generate(profile(user))
      push_reg = generate(push_registration(user, installation_id: "abc", platform: :android))

      assert {:ok,
              %PushRegistration{
                installation_id: "abc",
                platform: :ios,
                status: :active
              } =
                updated_push_reg} =
               Ash.create(
                 PushRegistration,
                 %{installation_id: "abc", platform: :ios},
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
                 %{installation_id: "abc", platform: :android},
                 action: :create,
                 actor: user
               )
    end
  end

  describe "update :invalidate" do
    test "marks a push registration as invalid" do
      user = generate(user())
      push_reg = generate(push_registration(user, installation_id: "abc"))

      assert {:ok, %PushRegistration{status: :invalid}} =
               Ash.update(push_reg, %{}, action: :invalidate)
    end
  end

  describe "read :read" do
    test "returns the push registration" do
      user = generate(user())
      generate(profile(user))
      push_reg = generate(push_registration(user, installation_id: "abc"))
      push_reg_id = push_reg.id

      assert {:ok, [%PushRegistration{id: ^push_reg_id}]} =
               Ash.read(PushRegistration, actor: user)
    end
  end

  describe "read :active_for_user" do
    test "returns only active registrations for the requested user" do
      user = generate(user())
      other_user = generate(user())
      active_registration = generate(push_registration(user, installation_id: "active"))
      generate(push_registration(user, installation_id: "invalid", status: :invalid))
      generate(push_registration(other_user, installation_id: "other"))

      query = Ash.Query.for_read(PushRegistration, :active_for_user, %{user_id: user.id})

      assert {:ok, [%PushRegistration{id: active_registration_id}]} =
               Ash.read(query, authorize?: false)

      assert active_registration_id == active_registration.id
    end
  end

  describe "destroy :destroy" do
    test "deletes a registration for its owner" do
      user = generate(user())
      push_reg = generate(push_registration(user, installation_id: "abc"))

      assert :ok = Ash.destroy(push_reg, action: :destroy, actor: user)

      assert {:ok, nil} =
               Ash.get(PushRegistration, push_reg.id,
                 authorize?: false,
                 not_found_error?: false
               )
    end
  end
end
