import Config

# Environment variables are read in runtime.exs, so a release picks them up when it boots.
config :api,
  ecto_repos: [Api.Repo],
  generators: [timestamp_type: :utc_datetime],
  auth_client: Api.Grpc.AuthClient

config :api, ApiWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Phoenix.Endpoint.Cowboy2Adapter,
  render_errors: [
    formats: [json: ApiWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: Api.PubSub,
  live_view: [signing_salt: "secret_salt"]

config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason
config :phoenix, :filter_parameters, ["password", "token"]

import_config "#{config_env()}.exs"
