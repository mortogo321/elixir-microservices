defmodule ApiWeb.ChannelCase do
  @moduledoc "For tests of the socket and its channels. `Api.FakeAuth` knows the users."

  use ExUnit.CaseTemplate

  using do
    quote do
      import Phoenix.ChannelTest

      @endpoint ApiWeb.Endpoint
    end
  end

  setup do
    Api.DataCase.setup_sandbox()
    Api.FakeAuth.accept_tokens()
  end
end
