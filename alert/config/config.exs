import Config

config :alert,
  rabbitmq_exchange: "events",
  rabbitmq_queue: "alert.user_signup",
  rabbitmq_max_retries: 5,
  rabbitmq_retry_min_ms: 1_000,
  rabbitmq_retry_max_ms: 30_000,
  rabbitmq_reconnect_interval_ms: 5_000

config :alert, Alert.Mailer, adapter: Swoosh.Adapters.SMTP

# Disable Swoosh API client (we use SMTP, not API)
config :swoosh, :api_client, false

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

import_config "#{config_env()}.exs"
