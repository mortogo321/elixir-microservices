import Config

config :auth, Auth.Repo,
  stacktrace: true,
  show_sensitive_data_on_connection_error: true

config :logger, :default_formatter, format: "[$level] $message\n"
