import Config

config :api, Api.Repo,
  stacktrace: true,
  show_sensitive_data_on_connection_error: true

config :api, ApiWeb.Endpoint,
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  watchers: []

config :api, dev_routes: true

config :logger, :default_formatter, format: "[$level] $message\n"

config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime
