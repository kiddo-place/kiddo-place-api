defmodule Kiddo.Gettext do
  @moduledoc """
  A module providing Internationalization with a gettext-based API.

  By using [Gettext](https://gettext.hexdocs.pm), your module compiles translations
  that you can use in your application. To use this Gettext backend module,
  call `use Gettext` and pass it as an option:

      use Gettext, backend: Kiddo.Gettext

      # Simple translation
      gettext("Here is the string to translate")

      # Plural translation
      ngettext("Here is the string to translate",
               "Here are the strings to translate",
               3)

      # Domain-based translation
      dgettext("errors", "Here is the error message to translate")

  See the [Gettext Docs](https://gettext.hexdocs.pm) for detailed usage.
  """
  use Gettext.Backend, otp_app: :kiddo

  def known_locales, do: Gettext.known_locales(__MODULE__)

  def default_locale, do: __gettext__(:default_locale)

  def user_locale(%{locale: locale}) when is_binary(locale) do
    case Enum.find(known_locales(), &(normalize_locale(&1) == normalize_locale(locale))) do
      nil -> :invalid
      locale -> {:ok, locale}
    end
  end

  def user_locale(%{locale: nil}), do: :none
  def user_locale(%{locale: _locale}), do: :invalid
  def user_locale(_user), do: :none

  def with_user_locale(user, fun) when is_function(fun, 0) do
    locale =
      case user_locale(user) do
        {:ok, locale} -> locale
        _ -> default_locale()
      end

    Gettext.with_locale(__MODULE__, locale, fun)
  end

  def with_user_locale_by_id(user_id, fun) when is_function(fun, 0) do
    case Ash.get(Kiddo.Accounts.User, user_id, authorize?: false) do
      {:ok, user} -> with_user_locale(user, fun)
      _ -> with_user_locale(%{}, fun)
    end
  end

  defp normalize_locale(locale) do
    locale
    |> String.replace("_", "-")
    |> String.downcase()
  end
end
