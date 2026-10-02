defmodule Kiddo.Events.Reporter.DiscordTest do
  use Kiddo.DataCase, async: false

  import Kiddo.Generator

  alias Kiddo.Events.Reporter.Discord

  setup do
    previous_config = Application.get_env(:kiddo, :discord_feed)

    Application.put_env(:kiddo, :discord_feed,
      webhook_url: "https://kiddo.test/discord",
      req_options: [plug: {Req.Test, __MODULE__}]
    )

    on_exit(fn -> Application.put_env(:kiddo, :discord_feed, previous_config) end)
    :ok
  end

  test "sends an event as discord message" do
    author = generate(user())
    generate(profile(author))
    place = generate(place())
    activity = generate(activity(author, place_id: place.id))

    event =
      generate(
        event(
          type: "activity.created",
          aggregate_id: activity.id,
          dedupe_key: Kiddo.Social.Activity.created_event_dedupe_key(activity),
          payload: Kiddo.Social.Activity.event_payload(activity),
          actor_id: author.id
        )
      )

    Req.Test.expect(__MODULE__, fn conn ->
      assert conn.method == "POST"
      assert conn.host == "kiddo.test"
      assert conn.request_path == "/discord"

      {:ok, body, conn} = Plug.Conn.read_body(conn)
      body = Jason.decode!(body)

      assert Enum.at(body["embeds"], 0)["title"] == "A user created a new activity"

      assert Enum.at(body["embeds"], 0)["fields"] == [
               %{
                 "name" => "Activity",
                 "value" =>
                   "[#{activity.id}](https://api.kiddo.place/ops/admin?domain=Social&resource=Activity&table=&primary_key=#{activity.id}&action_type=read)",
                 "inline" => true
               },
               %{
                 "name" => "User",
                 "value" =>
                   "[#{author.id}](https://api.kiddo.place/ops/admin?domain=Accounts&resource=User&table=&primary_key=#{author.id}&action_type=read)",
                 "inline" => true
               },
               %{
                 "name" => "Place",
                 "value" =>
                   "[#{activity.place_id}](https://api.kiddo.place/ops/admin?domain=Places&resource=Place&table=&primary_key=#{activity.place_id}&action_type=read)",
                 "inline" => true
               },
               %{
                 "name" => "Place Name",
                 "value" => activity.place_snapshot.name,
                 "inline" => true
               },
               %{
                 "name" => "Created at",
                 "value" => DateTime.to_iso8601(activity.created_at)
               }
             ]

      Req.Test.json(conn, "")
    end)

    assert :ok = Discord.send_event(event)
  end

  test "returns non-2xx discord responses as errors" do
    event = %Kiddo.Events.Event{
      id: "event-id",
      type: "test",
      created_at: DateTime.utc_now()
    }

    Req.Test.expect(__MODULE__, fn conn ->
      conn
      |> Plug.Conn.put_status(400)
      |> Req.Test.json(%{"message" => "Invalid Webhook Token"})
    end)

    assert {:error, {:discord_http_error, 400, %{"message" => "Invalid Webhook Token"}}} =
             Discord.send_event(event)
  end
end
