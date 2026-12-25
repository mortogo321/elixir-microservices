defmodule Api.MessagesTest do
  use Api.DataCase

  import Ecto.Changeset, only: [traverse_errors: 2]

  alias Api.{Messages, Repo}
  alias Api.Accounts.User
  alias Api.Messages.Message

  setup do
    Repo.insert!(%User{id: 1, name: "Ann"})
    Phoenix.PubSub.subscribe(Api.PubSub, "messages")
  end

  defp errors(content) do
    {:error, changeset} = Messages.create_message(1, %{content: content})
    traverse_errors(changeset, fn {message, _opts} -> message end)
  end

  test "every change is broadcast with the author" do
    {:ok, message} = Messages.create_message(1, %{content: "hi"})
    assert_receive {:new_message, %Message{content: "hi", user: %User{id: 1, name: "Ann"}}}

    {:ok, message} = Messages.update_message(message, %{content: "hello"})
    assert_receive {:message_updated, %Message{content: "hello", user: %User{id: 1}}}

    {:ok, _} = Messages.delete_message(message)
    assert_receive {:message_deleted, %Message{user_id: 1}}
    assert Messages.fetch_message(message.id) == {:error, :not_found}
  end

  test "an invalid message is neither stored nor broadcast" do
    assert errors(nil) == %{content: ["can't be blank"]}
    assert errors("   ") == %{content: ["can't be blank"]}
    assert errors("a\0b") == %{content: ["must not contain a NUL byte"]}
    assert %{content: [_]} = errors(String.duplicate("a", 1001))

    assert Repo.all(Message) == []
    refute_received {:new_message, %Message{user_id: 1}}
  end

  test "the author cannot be set from the attributes" do
    assert {:ok, %Message{user_id: 1} = message} =
             Messages.create_message(1, %{"content" => "hi", "user_id" => 2})

    assert {:ok, %Message{user_id: 1}} =
             Messages.update_message(message, %{"content" => "hello", "user_id" => 2})
  end

  test "list_messages/1 returns the latest messages, the oldest first" do
    for content <- ~w(one two three),
        do: {:ok, _} = Messages.create_message(1, %{content: content})

    assert Enum.map(Messages.list_messages(2), & &1.content) == ["two", "three"]
  end
end
