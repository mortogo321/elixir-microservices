defmodule ApiWeb.Plugs.Authenticate do
  @moduledoc "Requires a valid access token and assigns its account as `:current_user`."

  @behaviour Plug

  import Plug.Conn

  alias Api.Accounts
  alias ApiWeb.FallbackController

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    with ["Bearer " <> token] <- get_req_header(conn, "authorization"),
         # A header can hold any bytes, but gRPC only sends text
         true <- String.valid?(token),
         {:ok, account} <- Accounts.authenticate(token) do
      assign(conn, :current_user, account)
    else
      {:error, reason} -> refuse(conn, reason)
      _no_token -> refuse(conn, :unauthenticated)
    end
  end

  defp refuse(conn, reason), do: conn |> FallbackController.call({:error, reason}) |> halt()
end
