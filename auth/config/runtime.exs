import Config

if config_env() != :test do
  # Development falls back to the local defaults; production has to be explicit.
  env = fn name, dev_default ->
    if config_env() == :prod,
      do: System.fetch_env!(name),
      else: System.get_env(name, dev_default)
  end

  config :auth, Auth.Repo,
    username: env.("POSTGRES_USER", "postgres"),
    password: env.("POSTGRES_PASSWORD", "postgres"),
    hostname: env.("POSTGRES_HOST", "localhost"),
    database: env.("POSTGRES_DB", "auth_dev"),
    pool_size: String.to_integer(System.get_env("POOL_SIZE", "10"))

  config :auth, :grpc, port: String.to_integer(System.get_env("GRPC_PORT", "50051"))

  jwt_secret_key = env.("JWT_SECRET_KEY", "dev_jwt_secret_key_at_least_32_characters_long")

  if byte_size(jwt_secret_key) < 32 do
    raise "JWT_SECRET_KEY must be at least 32 bytes long"
  end

  config :auth, :jwt,
    secret_key: jwt_secret_key,
    access_token_ttl: String.to_integer(System.get_env("ACCESS_TOKEN_TTL", "3600")),
    refresh_token_ttl: String.to_integer(System.get_env("REFRESH_TOKEN_TTL", "604800"))

  config :auth, :rabbitmq,
    host: env.("RABBITMQ_HOST", "localhost"),
    username: env.("RABBITMQ_USER", "guest"),
    password: env.("RABBITMQ_PASS", "guest")
end
