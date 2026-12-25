defmodule ApiWeb.RoomChannelTest do
  use ApiWeb.ChannelCase

  alias ApiWeb.UserSocket

  defp join_room(topic) do
    {:ok, socket} = connect(UserSocket, %{"token" => "token-1"})
    {:ok, _reply, socket} = subscribe_and_join(socket, topic)
    socket
  end

  test "a shout reaches the room, without the e-mail of the sender" do
    push(join_room("room:42"), "shout", %{"message" => "hi"})
    assert_broadcast "shout", %{message: "hi", user: user, timestamp: %DateTime{}}
    assert user == %{id: 1, name: "User 1"}
  end

  test "a ping is answered" do
    ref = push(join_room("room:42"), "ping", %{})
    assert_reply ref, :ok, %{pong: %DateTime{}}
  end
end
