defmodule Auth.DataCase do
  @moduledoc """
  Runs each test in a database transaction that is rolled back afterwards.

  Without `async: true` the connection is shared, so the gRPC server's own
  processes see the data of the test.
  """

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  setup tags do
    pid = Sandbox.start_owner!(Auth.Repo, shared: not tags[:async])
    on_exit(fn -> Sandbox.stop_owner(pid) end)
  end
end
