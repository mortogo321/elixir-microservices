defmodule Auth.Release do
  @moduledoc """
  Database setup for a release, where Mix is not available:

      bin/auth eval "Auth.Release.migrate()"
  """

  @app :auth

  @doc "Creates the database if it does not exist yet, then runs the pending migrations."
  def migrate do
    Application.load(@app)

    for repo <- Application.fetch_env!(@app, :ecto_repos) do
      case repo.__adapter__().storage_up(repo.config()) do
        :ok -> :ok
        {:error, :already_up} -> :ok
        {:error, reason} -> raise "could not create the database: #{inspect(reason)}"
      end

      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end
end
