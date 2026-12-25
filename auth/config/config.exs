import Config

# Environment variables are read in runtime.exs, so a release picks them up when it boots.
config :auth,
  ecto_repos: [Auth.Repo],
  rabbitmq_exchange: "events"

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

import_config "#{config_env()}.exs"
