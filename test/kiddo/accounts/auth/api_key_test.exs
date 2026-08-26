defmodule Kiddo.Accounts.Auth.ApiKeyTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Accounts.Auth.ApiKey

  test "creates an API key and exposes it only as action metadata" do
    assert {:ok, user} =
             Kiddo.Accounts.find_or_create_user_from_identity(
               "test",
               %{"sub" => Ecto.UUID.generate()}
             )

    assert {:ok, api_key} =
             Ash.create(
               ApiKey,
               %{user_id: user.id, expires_at: DateTime.add(DateTime.utc_now(), 3600, :second)},
               action: :create,
               domain: Kiddo.Accounts,
               context: %{private: %{ash_authentication?: true}}
             )

    plaintext_api_key = Ash.Resource.get_metadata(api_key, :plaintext_api_key)
    assert is_binary(plaintext_api_key)
    assert String.starts_with?(plaintext_api_key, "kiddo_")
  end
end
