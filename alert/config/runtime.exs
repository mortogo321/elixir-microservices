import Config

# Development and the tests fall back to the local defaults; production has to be explicit.
env = fn name, local_default ->
  if config_env() == :prod,
    do: System.fetch_env!(name),
    else: System.get_env(name, local_default)
end

config :alert,
  rabbitmq_host: env.("RABBITMQ_HOST", "localhost"),
  rabbitmq_user: env.("RABBITMQ_USER", "guest"),
  rabbitmq_pass: env.("RABBITMQ_PASS", "guest"),
  app_url: env.("APP_URL", "http://localhost:3000")

config :alert, Alert.Mailer,
  relay: env.("SMTP_HOST", "localhost"),
  port: String.to_integer(System.get_env("SMTP_PORT", "1025")),
  ssl: false,
  tls: :never,
  auth: :never
