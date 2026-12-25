defmodule Alert.Test.RaisingAdapter do
  @moduledoc "Swoosh adapter that always raises."
  use Swoosh.Adapter

  @impl true
  def deliver(email, _config), do: raise("cannot deliver to #{inspect(email.to)}")
end
