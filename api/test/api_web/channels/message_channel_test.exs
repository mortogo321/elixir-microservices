defmodule ApiWeb.MessageChannelTest do
  use ApiWeb.ChannelCase

  alias Api.{Accounts, Messages}
  alias ApiWeb.UserSocket

  setup do
    {:ok, _account} = Accounts.authenticate("token-2")
    {:ok, message} = Messages.create_message(2, %{content: "before"})

    {:ok, socket} = connect(UserSocket, %{"token" => "token-1"})
    {:ok, _reply, socket} = subscribe_and_join(socket, "messages:lobby")
    assert_push "messages_history", %{messages: [history]}

    %{socket: socket, message: message, history: history}
  end

  test "joining shows the messages so far", %{message: message, history: history} do
    assert history == %{
             id: message.id,
             content: "before",
             user: %{id: 2, name: "User 2"},
             inserted_at: message.inserted_at,
             updated_at: message.updated_at
           }
  end

  test "a new message is confirmed and shown to everybody", %{socket: socket} do
    ref = push(socket, "new_message", %{"content" => "hi", "user_id" => 2})

    assert_reply ref, :ok, %{message: message}
    assert %{content: "hi", user: %{id: 1, name: "User 1"}} = message
    assert_push "new_message", %{message: ^message}
  end

  test "an invalid message is refused with the reason", %{socket: socket} do
    ref = push(socket, "new_message", %{"content" => ""})

    assert_reply ref, :error, %{errors: %{content: ["can't be blank"]}}
    refute_push "new_message", _, 50
  end

  test "changes made over HTTP are shown", %{message: %{id: id} = message} do
    {:ok, message} = Messages.update_message(message, %{content: "after"})
    assert_push "message_updated", %{message: %{id: ^id, content: "after"}}

    {:ok, _} = Messages.delete_message(message)
    assert_push "message_deleted", %{message_id: ^id}
  end
end
