defmodule KiddoWeb.Api.InviteCodeApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  alias Kiddo.Accounts.User

  @router KiddoWeb.AshJsonApiRouter

  describe "POST /invite_codes/validate" do
    test "validates an existing invite code for an authenticated user" do
      user = create_user()
      owner = generate(user())
      generate(profile(owner))
      friend_code = generate(friend_code(owner, code: "ABCD23"))

      response =
        Kiddo.Social
        |> post("/invite_codes/validate", %{"data" => %{"invite_code" => friend_code.code}},
          status: 201,
          actor: user,
          router: @router
        )

      assert response.resp_body == %{"valid" => true}
    end

    test "validates the static invite code" do
      user = create_user()

      response =
        Kiddo.Social
        |> post("/invite_codes/validate", %{"data" => %{"invite_code" => "HEYKIDDO"}},
          status: 201,
          actor: user,
          router: @router
        )

      assert response.resp_body == %{"valid" => true}
    end

    test "returns false for an invalid friend code" do
      user = create_user()

      response =
        Kiddo.Social
        |> post("/invite_codes/validate", %{"data" => %{"invite_code" => "INVALID"}},
          status: 201,
          actor: user,
          router: @router
        )

      assert response.resp_body == %{"valid" => false}
    end

    test "requires authentication" do
      Kiddo.Social
      |> post("/invite_codes/validate", %{"data" => %{"invite_code" => "HEYKIDDO"}},
        status: 403,
        router: @router
      )
      |> assert_has_error(%{"code" => "forbidden"})
    end

    test "limits validation attempts per actor" do
      user = create_user()

      responses =
        for _attempt <- 1..21 do
          Kiddo.Social
          |> post("/invite_codes/validate", %{"data" => %{"invite_code" => "HEYKIDDO"}},
            actor: user,
            router: @router
          )
        end

      assert Enum.take(responses, 20) |> Enum.map(& &1.status) == List.duplicate(201, 20)
      assert List.last(responses).status == 429
    end
  end

  defp create_user do
    Ash.create!(User, %{},
      action: :create,
      domain: Kiddo.Accounts,
      context: %{private: %{ash_authentication?: true}}
    )
  end
end
