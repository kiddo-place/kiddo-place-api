defmodule Kiddo.Accounts.ProfileTest do
  use Kiddo.DataCase, async: true

  alias Kiddo.Accounts.Profile
  alias Kiddo.Accounts.User

  setup do
    user_id = Ecto.UUID.generate()
    Repo.insert_all("users", [%{id: Ecto.UUID.dump!(user_id)}])

    %{user: struct(User, id: user_id)}
  end

  test "a user can create their profile", %{user: user} do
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

  test "a user can read their profile", %{user: user} do
    assert {:ok, profile} =
             Ash.create(
               Profile,
               %{display_name: "Batman", locale: "en", kids: []},
               action: :create,
               actor: user
             )

    assert {:ok, [read_profile]} = Ash.read(Profile, actor: user)
    assert read_profile.id == profile.id
  end

  test "a user cannot read another user's profile", %{user: user} do
    assert {:ok, profile} =
             Ash.create(
               Profile,
               %{display_name: "Batman", locale: "en", kids: []},
               action: :create,
               actor: user
             )

    other_user_id = Ecto.UUID.generate()
    Repo.insert_all("users", [%{id: Ecto.UUID.dump!(other_user_id)}])
    other_user = struct(User, id: other_user_id)

    assert {:ok, []} = Ash.read(Profile, actor: other_user)
    assert profile.user_id != other_user.id
  end

  test "a user can only create one profile", %{user: user} do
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

  describe "validations" do
    test "display_name is required", %{user: user} do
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

    test "locale is required", %{user: user} do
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

    test "kids is required", %{user: user} do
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

  test "the profile exposes only read and create routes" do
    actions = Ash.Resource.Info.actions(Profile)
    assert Enum.map(actions, & &1.name) == [:read, :create]

    routes = AshJsonApi.Resource.Info.routes(Profile, Kiddo.Accounts)
    assert Enum.map(routes, & &1.type) == [:get, :post]
    refute Enum.any?(routes, &(&1.type == :delete))
  end
end
