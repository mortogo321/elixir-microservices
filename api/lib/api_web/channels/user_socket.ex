defmodule ApiWeb.UserSocket do
  use Phoenix.Socket

  alias Api.Accounts

  channel "room:*", ApiWeb.RoomChannel
  channel "messages:lobby", ApiWeb.MessageChannel

  @impl true
  def connect(%{"token" => token}, socket, _connect_info) when is_binary(token) do
    case Accounts.authenticate(token) do
      {:ok, account} -> {:ok, assign(socket, :current_user, account)}
      {:error, _reason} -> :error
    end
  end

  def connect(_params, _socket, _connect_info), do: :error

  @impl true
  def id(socket), do: "user_socket:#{socket.assigns.current_user.id}"
end
