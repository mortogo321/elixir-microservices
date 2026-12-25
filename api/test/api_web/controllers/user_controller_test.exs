defmodule ApiWeb.UserControllerTest do
  use ApiWeb.ConnCase

  defp get_as(conn, id, path), do: conn |> sign_in(id) |> get(path) |> assert_documented()

  test "GET /api/users/me returns the account, with its e-mail", %{conn: conn} do
    conn = get_as(conn, 1, "/api/users/me")

    assert json_response(conn, 200) == %{
             "user" => %{
               "id" => 1,
               "email" => "user1@example.com",
               "name" => "User 1",
               "created_at" => "2026-01-02T03:04:05Z",
               "updated_at" => "2026-01-02T03:04:05Z"
             }
           }
  end

  test "other users are shown without their e-mail", %{conn: conn} do
    get_as(conn, 1, "/api/users/me")
    ann = %{"id" => 1, "name" => "User 1"}
    bob = %{"id" => 2, "name" => "User 2"}

    assert conn |> get_as(2, "/api/users") |> json_response(200) == %{"users" => [ann, bob]}
    assert conn |> get_as(2, "/api/users/1") |> json_response(200) == %{"user" => ann}
  end

  test "GET /api/users/:id reports an unknown user", %{conn: conn} do
    conn = get_as(conn, 1, "/api/users/9223372036854775807")
    assert json_response(conn, 404) == %{"errors" => %{"detail" => "Not Found"}}
  end

  test "GET /api/users/:id refuses an id that cannot exist", %{conn: conn} do
    for id <- ["abc", "0", "-1", "9223372036854775808"] do
      conn = get_as(conn, 1, "/api/users/#{id}")
      assert %{"errors" => %{"id" => [_]}} = json_response(conn, 422)
    end
  end

  test "every route requires a token", %{conn: conn} do
    for path <- ["/api/users", "/api/users/me", "/api/users/1"] do
      conn = conn |> get(path) |> assert_documented()
      assert json_response(conn, 401) == %{"error" => "unauthenticated"}
    end
  end
end
