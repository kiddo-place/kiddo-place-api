defmodule Kiddo.Accounts.ProfileTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Accounts.Profile

  describe "create :create" do
    test "creates a profile for the actor" do
      user = generate(user())

      assert {:ok, profile} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", locale: "en", kids: []},
                 action: :create,
                 actor: user
               )

      assert profile.user_id == user.id
      assert profile.display_name == "Batman"
      assert profile.locale == "en"
      assert profile.kids == []
    end

    test "can only create one profile" do
      user = generate(user())
      attrs = %{display_name: "Batman", locale: "en", kids: []}

      assert {:ok, _profile} = Ash.create(Profile, attrs, action: :create, actor: user)

      assert {:error,
              %Ash.Error.Invalid{
                errors: [
                  %Ash.Error.Changes.InvalidAttribute{
                    field: :user_id,
                    message: "has already been taken"
                  }
                ]
              }} =
               Ash.create(Profile, attrs, action: :create, actor: user)
    end

    test "requires a display_name" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :display_name}]
              }} =
               Ash.create(
                 Profile,
                 %{locale: "en", kids: []},
                 action: :create,
                 actor: user
               )
    end

    test "requires a locale" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :locale}]
              }} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", kids: []},
                 action: :create,
                 actor: user
               )
    end

    test "requires kids" do
      user = generate(user())

      assert {:error,
              %Ash.Error.Invalid{
                errors: [%Ash.Error.Changes.Required{field: :kids}]
              }} =
               Ash.create(
                 Profile,
                 %{display_name: "Batman", locale: "en"},
                 action: :create,
                 actor: user
               )
    end
  end

  describe "read :read" do
    test "returns the actor's profile" do
      user = generate(user())
      created_profile = generate(profile(user))

      assert {:ok, [profile]} = Ash.read(Profile, actor: user)
      assert profile.id == created_profile.id
    end

    test "cannot read another user's profile" do
      user_a = generate(user())
      profile_user_a = generate(profile(user_a))
      user_b = generate(user())

      assert {:error, %Ash.Error.Invalid{errors: [%Ash.Error.Query.NotFound{}]}} =
               Ash.get(Profile, profile_user_a.id,
                 actor: user_b,
                 domain: Kiddo.Accounts
               )
    end

    test "only lists the actor's profiles" do
      user_a = generate(user())
      _profile = generate(profile(user_a))
      user_b = generate(user())

      assert {:ok, []} = Ash.read(Profile, actor: user_b)
    end
  end

  describe "update :update" do
    test "updates a profile" do
      user = generate(user())
      profile = generate(profile(user))

      assert {:ok, updated_profile} =
               Ash.update(
                 profile,
                 %{display_name: "Not Batman"},
                 action: :update,
                 actor: user
               )

      assert updated_profile.display_name == "Not Batman"
    end

    test "cannot update another user's profile" do
      user_a = generate(user())
      profile_user_a = generate(profile(user_a))
      user_b = generate(user())

      assert {:error, %Ash.Error.Forbidden{}} =
               Ash.update(
                 profile_user_a,
                 %{display_name: "Not Batman"},
                 action: :update,
                 actor: user_b
               )

      assert {:ok, unchanged_profile} =
               Ash.get(Profile, profile_user_a.id, domain: Kiddo.Accounts, authorize?: false)

      assert unchanged_profile.display_name == "Batman"
    end
  end
end
