import Config

config :auth, Auth.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "auth_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10

config :auth, :grpc, port: 50_052

config :auth, :jwt,
  secret_key: "test_jwt_secret_key_min_32_chars_long",
  access_token_ttl: 3600,
  refresh_token_ttl: 604_800

config :auth, :rabbitmq, host: "localhost", username: "guest", password: "guest"
config :auth, rabbitmq_exchange: "auth_test.events"

# The cheapest cost bcrypt allows
config :bcrypt_elixir, log_rounds: 4

config :logger, level: :warning
