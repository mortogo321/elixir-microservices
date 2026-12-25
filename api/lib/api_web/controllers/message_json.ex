defmodule ApiWeb.MessageJSON do
  @moduledoc "Renders messages, for the controller and the channel."

  alias ApiWeb.UserJSON

  def index(%{messages: messages}), do: %{messages: Enum.map(messages, &data/1)}
  def show(%{message: message}), do: %{message: data(message)}

  # Anybody can read the messages, so the author is limited to the public fields
  defp data(message) do
    message
    |> Map.take([:id, :content, :inserted_at, :updated_at])
    |> Map.put(:user, UserJSON.public(message.user))
  end
end
