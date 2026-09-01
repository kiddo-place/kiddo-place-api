defmodule Kiddo.Apps.RemoteConfigTest do
  use Kiddo.DataCase, async: true

  import Kiddo.Generator

  alias Kiddo.Apps.RemoteConfig

  describe "read :read" do
    test "returns values with no authorization" do
      generate(remote_config(key: "foo", value: %{hello: "world"}))
      generate(remote_config(key: "bar", value: %{hallo: "welt"}, description: "Auf deutsch"))

      assert {:ok,
              [
                %RemoteConfig{key: "foo", value: %{"hello" => "world"}},
                %RemoteConfig{key: "bar", value: %{"hallo" => "welt"}}
              ]} = Ash.read(RemoteConfig)
    end
  end
end
