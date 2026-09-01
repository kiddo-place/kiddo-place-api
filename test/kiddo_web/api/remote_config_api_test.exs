defmodule KiddoWeb.Api.RemoteConfigApiTest do
  use Kiddo.DataCase, async: false

  import AshJsonApi.Test
  import Kiddo.Generator

  @router KiddoWeb.AshJsonApiRouter

  describe "GET /remote_config" do
    test "returns all config values without authorization" do
      generate(remote_config(key: "foo", value: %{hello: "world"}))
      generate(remote_config(key: "bar", value: %{hallo: "welt"}, description: "Auf deutsch"))

      Kiddo.Apps
      |> get(
        "/remote_config",
        status: 200,
        actor: nil,
        router: @router
      )
      |> assert_data_matches([
        %{
          "type" => "remote_config",
          "id" => "foo",
          "attributes" => %{
            "key" => "foo",
            "value" => %{"hello" => "world"}
          }
        },
        %{
          "type" => "remote_config",
          "id" => "bar",
          "attributes" => %{
            "key" => "bar",
            "value" => %{"hallo" => "welt"}
          }
        }
      ])
    end

    test "does not return the description" do
      generate(remote_config(key: "bar", value: %{hallo: "welt"}, description: "Auf deutsch"))

      Kiddo.Apps
      |> get(
        "/remote_config",
        status: 200,
        actor: nil,
        router: @router
      )
      |> assert_data_matches([
        %{
          "type" => "remote_config",
          "id" => "bar",
          "attributes" => attributes
        }
      ])

      assert Map.has_key?(attributes, "key") == true
      assert Map.has_key?(attributes, "description") == false
    end
  end

  describe "GET /remote_config/:key" do
    test "returns a config value without authorization" do
      generate(remote_config(key: "foo", value: %{hello: "world"}))
      generate(remote_config(key: "bar", value: %{hallo: "welt"}, description: "Auf deutsch"))

      Kiddo.Apps
      |> get(
        "/remote_config/foo",
        status: 200,
        actor: nil,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "remote_config",
        "id" => "foo",
        "attributes" => %{
          "key" => "foo",
          "value" => %{"hello" => "world"}
        }
      })
    end

    test "does not return a config value by its ID" do
      config = generate(remote_config(key: "foo", value: %{hello: "world"}))

      Kiddo.Apps
      |> get(
        "/remote_config/#{config.id}",
        status: 404,
        actor: nil,
        router: @router
      )
      |> assert_has_error(%{"code" => "not_found"})
    end

    test "does not return the config description" do
      generate(remote_config(key: "bar", value: %{hallo: "welt"}, description: "Auf deutsch"))

      Kiddo.Apps
      |> get(
        "/remote_config/bar",
        status: 200,
        actor: nil,
        router: @router
      )
      |> assert_data_matches(%{
        "type" => "remote_config",
        "id" => "bar",
        "attributes" => attributes
      })

      assert Map.has_key?(attributes, "key") == true
      assert Map.has_key?(attributes, "description") == false
    end
  end
end
