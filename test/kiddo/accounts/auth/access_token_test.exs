defmodule Kiddo.Accounts.Auth.AccessTokenTest do
  use Kiddo.DataCase, async: false

  alias Kiddo.Accounts.Auth.AccessToken

  test "supports access-token revocation through its AshAuthentication interface" do
    assert {:ok, user} =
             Kiddo.Accounts.find_or_create_user_from_identity(
               "test",
               %{"sub" => Ecto.UUID.generate()}
             )

    assert {:ok, %{access_token: access_token}} =
             Kiddo.Accounts.issue_session_for_user(user.id)

    refute AshAuthentication.TokenResource.token_revoked?(AccessToken, access_token,
             domain: Kiddo.Accounts,
             context: %{private: %{ash_authentication?: true}}
           )

    assert :ok =
             AshAuthentication.TokenResource.Actions.revoke(AccessToken, access_token,
               domain: Kiddo.Accounts,
               context: %{private: %{ash_authentication?: true}}
             )

    assert AshAuthentication.TokenResource.token_revoked?(AccessToken, access_token,
             domain: Kiddo.Accounts,
             context: %{private: %{ash_authentication?: true}}
           )
  end
end
