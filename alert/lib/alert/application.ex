defmodule Alert.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children =
      if Application.get_env(:alert, :start_consumer, true), do: [Alert.Consumer], else: []

    opts = [strategy: :one_for_one, name: Alert.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
