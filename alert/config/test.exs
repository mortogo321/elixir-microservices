import Config

config :logger, level: :warning

# Tests start the consumer themselves.
config :alert,
  start_consumer: false,
  rabbitmq_exchange: "alert_test.events",
  rabbitmq_queue: "alert_test.user_signup",
  rabbitmq_max_retries: 2,
  rabbitmq_retry_min_ms: 50,
  rabbitmq_retry_max_ms: 100,
  rabbitmq_reconnect_interval_ms: 100

config :alert, Alert.Mailer, adapter: Swoosh.Adapters.Test
