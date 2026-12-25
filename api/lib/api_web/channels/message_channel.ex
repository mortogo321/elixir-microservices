defmodule ApiWeb.MessageChannel do
  @moduledoc false
  use ApiWeb, :channel

  alias Api.Messages
  alias ApiWeb.{ErrorJSON, MessageJSON}

  @impl true
  def join("messages:lobby", _payload, socket) do
    send(self(), :after_join)
    {:ok, socket}
  end

  @impl true
  def handle_info(:after_join, socket) do
    Phoenix.PubSub.subscribe(Api.PubSub, "messages")
    push(socket, "messages_history", MessageJSON.index(%{messages: Messages.list_messages()}))
    {:noreply, socket}
  end

  def handle_info({:message_deleted, message}, socket) do
    push(socket, "message_deleted", %{message_id: message.id})
    {:noreply, socket}
  end

  def handle_info({event, message}, socket) when event in [:new_message, :message_updated] do
    push(socket, to_string(event), MessageJSON.show(%{message: message}))
    {:noreply, socket}
  end

  @impl true
  def handle_in("new_message", payload, socket) do
    case Messages.create_message(socket.assigns.current_user.id, payload) do
      {:ok, message} -> {:reply, {:ok, MessageJSON.show(%{message: message})}, socket}
      {:error, changeset} -> {:reply, {:error, ErrorJSON.changeset(changeset)}, socket}
    end
  end
end
