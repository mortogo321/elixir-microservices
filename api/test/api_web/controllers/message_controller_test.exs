defmodule ApiWeb.MessageControllerTest do
  use ApiWeb.ConnCase

  defp call(conn, method, path, body \\ nil)

  defp call(conn, method, path, nil),
    do: conn |> dispatch(@endpoint, method, path) |> assert_documented()

  defp call(conn, method, path, body),
    do: conn |> request_json(method, path, body) |> assert_documented()

  # Posts a message as user 1
  defp create(conn, content \\ "hi") do
    conn
    |> sign_in()
    |> call(:post, "/api/messages", %{message: %{content: content}})
    |> json_response(201)
    |> Map.fetch!("message")
  end

  test "everybody can read the messages, but not the e-mail of the authors", %{conn: conn} do
    first = create(conn, "one")
    second = create(conn, "two")

    conn = call(conn, :get, "/api/messages")
    assert json_response(conn, 200) == %{"messages" => [first, second]}
    assert %{"content" => "one", "user" => %{"id" => 1, "name" => "User 1"} = author} = first
    assert map_size(author) == 2
  end

  test "a message can be read, changed and deleted by its author", %{conn: conn} do
    %{"id" => id} = message = create(conn)
    path = "/api/messages/#{id}"
    conn = sign_in(conn)

    assert conn |> call(:get, path) |> json_response(200) == %{"message" => message}

    updated = call(conn, :put, path, %{message: %{content: "hello"}})
    assert %{"message" => %{"id" => ^id, "content" => "hello"}} = json_response(updated, 200)

    assert conn |> call(:delete, path) |> response(204) == ""
    assert conn |> call(:get, path) |> json_response(404)
  end

  test "nobody else can change or delete it", %{conn: conn} do
    %{"id" => id} = message = create(conn)
    path = "/api/messages/#{id}"
    other = sign_in(conn, 2)

    updated = call(other, :put, path, %{message: %{content: "hacked"}})
    assert json_response(updated, 403) == %{"error" => "You can only update your own messages"}

    deleted = call(other, :delete, path)
    assert json_response(deleted, 403) == %{"error" => "You can only delete your own messages"}

    assert other |> call(:get, path) |> json_response(200) == %{"message" => message}
  end

  test "the author is the signed-in user, whatever the body says", %{conn: conn} do
    body = %{message: %{content: "hi", user_id: 2, id: 99}, user_id: 2}
    conn = conn |> sign_in() |> call(:post, "/api/messages", body)

    assert %{"message" => %{"id" => id, "user" => %{"id" => 1}}} = json_response(conn, 201)
    assert id != 99
  end

  test "an invalid content is refused with the reason", %{conn: conn} do
    path = "/api/messages/#{create(conn)["id"]}"

    for content <- [nil, "", "   ", 1, "a\0b", String.duplicate("a", 1001)],
        {method, path} <- [post: "/api/messages", put: path] do
      conn = conn |> sign_in() |> call(method, path, %{message: %{content: content}})
      assert %{"errors" => %{"content" => [_ | _]}} = json_response(conn, 422)
    end

    conn = conn |> sign_in() |> call(:post, "/api/messages", %{content: "hi"})
    assert %{"errors" => %{"message" => [_]}} = json_response(conn, 422)
  end

  test "an unknown message is reported", %{conn: conn} do
    for {method, body} <- [get: nil, put: %{message: %{content: "hi"}}, delete: nil] do
      conn = conn |> sign_in() |> call(method, "/api/messages/1", body)
      assert json_response(conn, 404) == %{"errors" => %{"detail" => "Not Found"}}
    end
  end

  test "everything but reading the list requires a token", %{conn: conn} do
    body = %{message: %{content: "hi"}}

    for {method, path, body} <- [
          {:post, "/api/messages", body},
          {:get, "/api/messages/1", nil},
          {:put, "/api/messages/1", body},
          {:delete, "/api/messages/1", nil}
        ] do
      conn = call(conn, method, path, body)
      assert json_response(conn, 401) == %{"error" => "unauthenticated"}
    end
  end
end
