defmodule KiddoWeb.ErrorJSONTest do
  use KiddoWeb.ConnCase, async: true

  test "renders 404" do
    assert KiddoWeb.ErrorJSON.render("404.json", %{}) == %{errors: %{detail: "Not Found"}}
  end

  test "renders 500" do
    assert KiddoWeb.ErrorJSON.render("500.json", %{}) ==
             %{errors: %{detail: "Internal Server Error"}}
  end

  test "renders localized status messages" do
    assert Gettext.with_locale(Kiddo.Gettext, "de", fn ->
             KiddoWeb.ErrorJSON.render("404.json", %{})
           end) == %{errors: %{detail: "Nicht gefunden"}}
  end
end
