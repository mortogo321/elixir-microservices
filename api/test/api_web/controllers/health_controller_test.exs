defmodule ApiWeb.HealthControllerTest do
  use ApiWeb.ConnCase

  test "GET /api/health answers without a token", %{conn: conn} do
    conn = conn |> get("/api/health") |> assert_documented()
    assert %{"status" => "ok", "service" => "elixir-api"} = json_response(conn, 200)
  end

  test "an unknown route is answered in JSON", %{conn: conn} do
    conn = post(conn, "/api/users")
    assert json_response(conn, 404) == %{"errors" => %{"detail" => "Not Found"}}
  end
end
