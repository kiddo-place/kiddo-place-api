import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/kiddo start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :kiddo, KiddoWeb.Endpoint, server: true
end

config :kiddo, KiddoWeb.Endpoint, http: [port: String.to_integer(System.get_env("PORT", "4000"))]

if config_env() == :dev do
  google_authorized_parties =
    System.get_env("OAUTH_GOOGLE_AUTHORIZED_PARTIES", "")
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))

  # Reload browser tabs when matching files change.
  config :kiddo, KiddoWeb.Endpoint,
    live_reload: [
      web_console_logger: true,
      patterns: [
        # Static assets, except user uploads
        ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg)$"E,
        # Gettext translations
        ~r"priv/gettext/.*\.po$"E,
        # Router, Controllers, LiveViews and LiveComponents
        ~r"lib/kiddo_web/router\.ex$"E,
        ~r"lib/kiddo_web/(controllers|live|components)/.*\.(ex|heex)$"E
      ]
    ]

  config :kiddo, :fcm,
    enabled?: System.get_env("FCM_ENABLED", "false") in ~w(true 1),
    project_id: System.get_env("FCM_PROJECT_ID")

  config :kiddo, :sms_bird, %{
    api_key: System.get_env("BIRD_VERIFY_API_KEY"),
    base_url: "https://eu1.platform.bird.com"
  }

  config :kiddo, :auth_providers,
    google: [
      client_id: System.get_env("OAUTH_GOOGLE_CLIENT_ID"),
      authorized_parties: google_authorized_parties
    ],
    apple: [client_id: System.get_env("OAUTH_APPLE_CLIENT_ID")],
    mock_e2e: [client_id: System.get_env("OAUTH_MOCK_OAUTH2_CLIENT_ID")]

  config :kiddo, :places_data_source, github_token: System.get_env("GITHUB_DATA_SOURCE_TOKEN")
end

if config_env() == :prod do
  google_authorized_parties =
    System.get_env("OAUTH_GOOGLE_AUTHORIZED_PARTIES", "")
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))

  config :kiddo, :fcm,
    enabled?: System.get_env("FCM_ENABLED", "true") in ~w(true 1),
    project_id: System.get_env("FCM_PROJECT_ID")

  config :kiddo, :discord_feed, webhook_url: System.get_env("DISCORD_FEED_WEBHOOK_URL")

  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :kiddo, Kiddo.Repo,
    ssl: System.get_env("ECTO_SSL", "true") in ~w(true 1),
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    # For machines with several cores, consider starting multiple pools of `pool_size`
    # pool_count: 4,
    socket_options: maybe_ipv6

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"

  config :kiddo, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :kiddo, KiddoWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://bandit.hexdocs.pm/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base

  ops_origin_password =
    case System.get_env("OPS_ORIGIN_PASSWORD") do
      password when is_binary(password) and byte_size(password) > 0 -> password
      _ -> raise("Missing or empty environment variable `OPS_ORIGIN_PASSWORD`!")
    end

  config :kiddo,
    ops_origin_auth_enabled: true,
    ops_origin_password: ops_origin_password

  config :kiddo,
    access_token_signing_secret:
      System.get_env("ACCESS_TOKEN_SIGNING_SECRET") ||
        raise("Missing environment variable `ACCESS_TOKEN_SIGNING_SECRET`!")

  config :kiddo, :auth_providers,
    google: [
      client_id:
        System.get_env("OAUTH_GOOGLE_CLIENT_ID") ||
          raise("Missing environment variable `GOOGLE_CLIENT_ID`!"),
      authorized_parties: google_authorized_parties
    ],
    apple: [
      client_id:
        System.get_env("OAUTH_APPLE_CLIENT_ID") ||
          raise("Missing environment variable `APPLE_CLIENT_ID`!")
    ],
    mock_e2e: [
      client_id: System.get_env("OAUTH_MOCK_OAUTH2_CLIENT_ID")
    ]

  github_data_source_token =
    System.get_env("GITHUB_DATA_SOURCE_TOKEN") ||
      raise("Missing environment variable `GITHUB_DATA_SOURCE_TOKEN`!")

  config :kiddo, :places_data_source, github_token: github_data_source_token

  bird_verify_api_key =
    System.get_env("BIRD_VERIFY_API_KEY") ||
      raise("Missing environment variable `BIRD_VERIFY_API_KEY`!")

  config :kiddo, :sms_bird, %{
    api_key: bird_verify_api_key,
    base_url: "https://eu1.platform.bird.com"
  }

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :kiddo, KiddoWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://plug.hexdocs.pm/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :kiddo, KiddoWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.

  # ## Configuring the mailer
  #
  # In production you need to configure the mailer to use a different adapter.
  # Here is an example configuration for Mailgun:
  #
  #     config :kiddo, Kiddo.Mailer,
  #       adapter: Swoosh.Adapters.Mailgun,
  #       api_key: System.get_env("MAILGUN_API_KEY"),
  #       domain: System.get_env("MAILGUN_DOMAIN")
  #
  # Most non-SMTP adapters require an API client. Swoosh supports Req, Hackney,
  # and Finch out-of-the-box. This configuration is typically done at
  # compile-time in your config/prod.exs:
  #
  #     config :swoosh, :api_client, Swoosh.ApiClient.Req
  #
  # See https://swoosh.hexdocs.pm/Swoosh.html#module-installation for details.
end
