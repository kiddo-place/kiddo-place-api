defmodule Kiddo.Notifications.CloudMessaging.FCMTest do
  use Kiddo.DataCase, async: false

  import Kiddo.Generator

  alias Kiddo.Notifications.CloudMessaging.FCM

  setup do
    previous_config = Application.get_env(:kiddo, :fcm)

    Application.put_env(:kiddo, :fcm,
      enabled?: true,
      project_id: "test-project",
      token_provider: fn ->
        {:ok, struct(Goth.Token, token: "test-access-token")}
      end,
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    on_exit(fn -> Application.put_env(:kiddo, :fcm, previous_config) end)
    :ok
  end

  test "sends a notification to the registration installation id" do
    Req.Test.expect(__MODULE__, fn conn ->
      assert conn.method == "POST"
      assert conn.request_path == "/v1/projects/test-project/messages:send"
      assert Plug.Conn.get_req_header(conn, "authorization") == ["Bearer test-access-token"]

      {:ok, body, conn} = Plug.Conn.read_body(conn)
      body = Jason.decode!(body)

      assert body["message"]["token"] == "test-installation-id"
      assert body["message"]["notification"] == %{"title" => "Title", "body" => "Body"}
      assert body["message"]["data"] == %{"id" => "123", "count" => "2"}

      Req.Test.json(conn, %{"name" => "projects/test-project/messages/1"})
    end)

    user = generate(user())
    push_registration = generate(push_registration(user, installation_id: "test-installation-id"))

    notification =
      generate(
        notification(user,
          title: "Title",
          body: "Body",
          payload: %{"id" => "123", "count" => 2}
        )
      )

    assert :ok = FCM.send(notification, push_registration)
  end

  test "returns an invalid registration error for an unregistered device" do
    Req.Test.expect(__MODULE__, fn conn ->
      conn
      |> Plug.Conn.put_status(404)
      |> Req.Test.json(%{"error" => %{"status" => "UNREGISTERED"}})
    end)

    user = generate(user())

    push_registration =
      generate(push_registration(user, installation_id: "expired-installation-id"))

    notification =
      generate(
        notification(user,
          title: "Title",
          body: "Body",
          payload: %{}
        )
      )

    assert {:error, {:invalid_registration, _body}} = FCM.send(notification, push_registration)
  end
end
