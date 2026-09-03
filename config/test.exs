import Config
config :kiddo, Oban, testing: :manual

config :kiddo,
  access_token_signing_secret: "lFj+7IwlBj7+bNFSufKUtIPlYYO/kG8W",
  ops_origin_auth_enabled: true,
  ops_origin_password: "test-ops-origin-password"

config :bcrypt_elixir, log_rounds: 1
config :ash, policies: [show_policy_breakdowns?: true], disable_async?: true

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :kiddo, Kiddo.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "kiddo_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :kiddo, KiddoWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "8iLH6R+CEp+9lQD+2DIZfR42gdDg9CTljms9lZomH4WPzZWzmf7gGxJXOzqLz4/0",
  server: false

# In test we don't send emails
config :kiddo, Kiddo.Mailer, adapter: Swoosh.Adapters.Test

# Disable swoosh api client as it is only required for production adapters
config :swoosh, :api_client, false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true
