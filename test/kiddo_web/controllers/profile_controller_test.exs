defmodule KiddoWeb.ProfileControllerTest do
  use KiddoWeb.ConnCase, async: false

  alias Kiddo.Accounts.{Profile, User}

  test "authenticates bearer access tokens for profile reads", %{conn: conn} do
    {:ok, user} =
      Ash.create(User, %{},
        action: :create_from_identity,
        domain: Kiddo.Accounts,
        context: %{private: %{ash_authentication?: true}}
      )

    {:ok, %{access_token: access_token}} = Kiddo.Accounts.issue_session_for_user(user.id)

    {:ok, profile} =
      Ash.create(
        Profile,
        %{display_name: "Batman", locale: "en", kids: []},
        action: :create,
        actor: user,
        domain: Kiddo.Accounts
      )

    conn =
      conn
      |> put_req_header("accept", "application/vnd.api+json")
      |> put_req_header("authorization", "Bearer #{access_token}")
      |> get("/v1/profiles/#{profile.id}")

    assert %{"data" => %{"id" => id}} = json_response(conn, 200)
    assert id == profile.id
  end
end
