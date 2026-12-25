defmodule Api.Grpc.AuthClientTest do
  @moduledoc "Calls a real gRPC server, which a mock cannot stand in for."

  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias Api.Grpc.AuthClient
  alias GRPC.Client.Connection

  defmodule Server do
    @moduledoc false
    use GRPC.Server, service: Auth.AuthService.Service

    def login(%{email: "bug@example.com"}, _stream), do: raise("a bug in the service")
    def login(request, _stream), do: reply([request.email, request.password])
    def register(request, _stream), do: reply([request.email, request.password, request.name])
    def refresh_token(request, _stream), do: reply([request.refresh_token])

    def validate_token(request, _stream),
      do: %Auth.ValidateTokenResponse{valid: true, message: request.token}

    # Shows the test which fields have arrived
    defp reply(fields), do: %Auth.AuthResponse{success: true, message: Enum.join(fields, "|")}
  end

  defmodule Endpoint do
    @moduledoc false
    use GRPC.Endpoint
    run(Server)
  end

  @moduletag :capture_log
  @port 50_053

  setup do
    start_server()
    start_supervised!({AuthClient, "localhost:#{@port}"})
    :ok = Connection.await_ready(AuthClient)
  end

  defp start_server do
    options = [endpoint: Endpoint, port: @port, start_server: true]
    start_supervised!({GRPC.Server.Supervisor, options}, id: :server)
  end

  test "every call sends its fields and returns the reply" do
    assert {:ok, %Auth.AuthResponse{success: true, message: "ann@example.com|secret|Ann"}} =
             AuthClient.register("ann@example.com", "secret", "Ann")

    assert {:ok, %{message: "ann@example.com|secret|"}} =
             AuthClient.register("ann@example.com", "secret", nil)

    assert {:ok, %{message: "ann@example.com|secret"}} =
             AuthClient.login("ann@example.com", "secret")

    assert {:ok, %{message: "refresh"}} = AuthClient.refresh_token("refresh")

    assert {:ok, %Auth.ValidateTokenResponse{valid: true, message: "access"}} =
             AuthClient.validate_token("access")
  end

  test "a failure inside the service is logged and reported as an outage" do
    log =
      capture_log(fn ->
        assert AuthClient.login("bug@example.com", "secret") == {:error, :auth_unavailable}
      end)

    assert log =~ "The auth service did not answer login"
    refute log =~ "secret"
  end

  test "calls fail at once while the service is down, and work again when it is back" do
    stop_supervised!(:server)

    {milliseconds, result} =
      :timer.tc(fn -> AuthClient.login("ann@example.com", "secret") end, :millisecond)

    assert result == {:error, :auth_unavailable}
    assert milliseconds < 1_000

    start_server()
    :ok = Connection.await_ready(AuthClient, 10_000)
    assert {:ok, _} = AuthClient.login("ann@example.com", "secret")
  end
end
