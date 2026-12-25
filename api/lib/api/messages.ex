defmodule Api.Messages do
  @moduledoc """
  The public chat. Every change is broadcast on the `"messages"` topic of `Api.PubSub`.
  """

  import Ecto.Query

  alias Api.Messages.Message
  alias Api.Repo

  @doc "Returns the latest messages, the oldest of them first."
  def list_messages(limit \\ 50) do
    Repo.all(from m in Message, order_by: [desc: m.id], limit: ^limit, preload: :user)
    |> Enum.reverse()
  end

  def fetch_message(id) do
    case Repo.get(Message, id) do
      nil -> {:error, :not_found}
      message -> {:ok, Repo.preload(message, :user)}
    end
  end

  def create_message(user_id, attrs) do
    %Message{user_id: user_id}
    |> Message.changeset(attrs)
    |> Repo.insert()
    |> broadcast(:new_message)
  end

  def update_message(%Message{} = message, attrs) do
    message
    |> Message.changeset(attrs)
    |> Repo.update()
    |> broadcast(:message_updated)
  end

  def delete_message(%Message{} = message) do
    message
    |> Repo.delete()
    |> broadcast(:message_deleted)
  end

  defp broadcast({:ok, message}, event) do
    message = Repo.preload(message, :user)
    Phoenix.PubSub.broadcast(Api.PubSub, "messages", {event, message})
    {:ok, message}
  end

  defp broadcast({:error, changeset}, _event), do: {:error, changeset}
end
