defmodule Api.DataCase do
  @moduledoc """
  Runs each test in a database transaction that is rolled back afterwards.

  Never use it with `async: true`. The ids of the users are fixed, so transactions that run
  at the same time wait for each other, up to a deadlock.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  setup do
    setup_sandbox()
  end

  def setup_sandbox do
    pid = Sandbox.start_owner!(Api.Repo, shared: true)
    on_exit(fn -> Sandbox.stop_owner(pid) end)
  end
end
