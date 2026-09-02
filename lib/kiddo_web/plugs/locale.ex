defmodule KiddoWeb.Plugs.Locale do
  @behaviour Plug

  import Plug.Conn

  @backend Kiddo.Gettext

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _opts) do
    locale =
      case Kiddo.Gettext.user_locale(Ash.PlugHelpers.get_actor(conn)) do
        {:ok, locale} ->
          locale

        :invalid ->
          Kiddo.Gettext.default_locale()

        :none ->
          header_locale(conn) || Kiddo.Gettext.default_locale()
      end

    Gettext.put_locale!(@backend, locale)

    conn
    |> assign(:locale, locale)
    |> put_resp_header("content-language", locale)
  end

  defp header_locale(conn) do
    case get_req_header(conn, "accept-language") do
      [] ->
        nil

      headers ->
        available_locales = Kiddo.Gettext.known_locales()
        available_tags = Enum.map(available_locales, &String.to_atom/1)

        headers
        |> Enum.join(",")
        |> AcceptLanguage.negotiate(available_tags)
        |> case do
          nil -> nil
          selected -> Enum.find(available_locales, &(String.to_atom(&1) == selected))
        end
    end
  end
end
