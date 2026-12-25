defmodule Api.Grpc.AuthClient do
  @moduledoc """
  gRPC client of the auth service.

  All calls share one supervised connection, which reconnects by itself.
  """

  @behaviour Api.Grpc.AuthClientBehaviour

  alias Auth.AuthService.Stub
  alias GRPC.Client.Connection

  require Logger

  @timeout 5_000

  @doc "Runs the connection to `target`, a `host:port`, under a supervisor."
  def child_spec(target) do
    # Left to gun, a lost connection keeps calls waiting for their timeout. Without its
    # retries the connection process redials, and calls fail at once in the meantime.
    Connection.child_spec(name: __MODULE__, target: target, adapter_opts: [retry: 0])
  end

  @impl true
  def register(email, password, name) do
    call(:register, %Auth.RegisterRequest{email: email, password: password, name: name || ""})
  end

  @impl true
  def login(email, password) do
    call(:login, %Auth.LoginRequest{email: email, password: password})
  end

  @impl true
  def refresh_token(refresh_token) do
    call(:refresh_token, %Auth.RefreshTokenRequest{refresh_token: refresh_token})
  end

  @impl true
  def validate_token(access_token) do
    call(:validate_token, %Auth.ValidateTokenRequest{token: access_token})
  end

  defp call(rpc, request) do
    with {:ok, channel} <- Connection.get_channel(__MODULE__),
         {:ok, response} <- apply(Stub, rpc, [channel, request, [timeout: @timeout]]) do
      {:ok, response}
    else
      {:error, reason} ->
        Logger.error("The auth service did not answer #{rpc}: #{inspect(reason)}")
        {:error, :auth_unavailable}
    end
  end
end
