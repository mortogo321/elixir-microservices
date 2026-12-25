import Config

if config_env() != :test do
  # Development falls back to the local defaults; production has to be explicit.
  env = fn name, dev_default ->
    if config_env() == :prod,
      do: System.fetch_env!(name),
      else: System.get_env(name, dev_default)
  end

  config :api, Api.Repo,
    username: env.("POSTGRES_USER", "postgres"),
    password: env.("POSTGRES_PASSWORD", "postgres"),
    hostname: env.("POSTGRES_HOST", "localhost"),
    database: env.("POSTGRES_DB", "api_dev"),
    pool_size: String.to_integer(System.get_env("POOL_SIZE", "10"))

  config :api, ApiWeb.Endpoint,
    http: [ip: {0, 0, 0, 0}, port: String.to_integer(System.get_env("PORT", "4000"))],
    secret_key_base:
      env.(
        "SECRET_KEY_BASE",
        "dev_secret_key_base_that_is_at_least_64_characters_long_enough_for_dev"
      )

  config :api,
    auth_grpc_target:
      env.("AUTH_GRPC_HOST", "localhost") <> ":" <> System.get_env("AUTH_GRPC_PORT", "50051")
end

if config_env() == :prod do
  config :api, ApiWeb.Endpoint,
    server: true,
    url: [host: System.get_env("PHX_HOST", "localhost"), port: 443, scheme: "https"]
end
