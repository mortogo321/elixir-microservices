defmodule ApiWeb.AuthControllerTest do
  use ApiWeb.ConnCase

  import Mox

  alias Api.FakeAuth
  alias Api.Grpc.AuthClientMock

  setup :verify_on_exit!

  @credentials %{email: "user1@example.com", password: "password123"}

  defp session do
    {:ok,
     %Auth.AuthResponse{
       success: true,
       user: FakeAuth.account(),
       access_token: "access",
       refresh_token: "refresh",
       expires_in: 3600
     }}
  end

  defp refused(message), do: {:ok, %Auth.AuthResponse{success: false, message: message}}

  defp post_json(conn, path, body) do
    conn |> request_json(:post, path, body) |> assert_documented()
  end

  defp assert_session(body) do
    assert body == %{
             "user" => %{
               "id" => 1,
               "email" => "user1@example.com",
               "name" => "User 1",
               "created_at" => "2026-01-02T03:04:05Z",
               "updated_at" => "2026-01-02T03:04:05Z"
             },
             "access_token" => "access",
             "refresh_token" => "refresh",
             "expires_in" => 3600
           }
  end

  describe "POST /api/auth/register" do
    test "returns the session of the new user", %{conn: conn} do
      expect(AuthClientMock, :register, fn "user1@example.com", "password123", "Ann" ->
        session()
      end)

      user = Map.merge(@credentials, %{name: "Ann", role: "admin"})
      conn = post_json(conn, "/api/auth/register", %{user: user})
      assert_session(json_response(conn, 201))
    end

    test "the name is optional", %{conn: conn} do
      expect(AuthClientMock, :register, 2, fn _email, _password, nil -> session() end)

      for user <- [@credentials, Map.put(@credentials, :name, nil)] do
        assert conn |> post_json("/api/auth/register", %{user: user}) |> json_response(201)
      end
    end

    test "passes on why the auth service refused", %{conn: conn} do
      expect(AuthClientMock, :register, fn _, _, _ -> refused("email: has already been taken") end)

      conn = post_json(conn, "/api/auth/register", %{user: @credentials})
      assert json_response(conn, 422) == %{"error" => "email: has already been taken"}
    end

    test "names the invalid fields", %{conn: conn} do
      for {body, field} <- [
            {%{}, "user"},
            {%{user: "ann"}, "user"},
            {%{user: Map.delete(@credentials, :password)}, "password"},
            {%{user: %{@credentials | password: "12345"}}, "password"},
            {%{user: %{@credentials | email: %{a: 1}}}, "email"}
          ] do
        conn = post_json(conn, "/api/auth/register", body)
        assert %{"errors" => %{^field => [_ | _]}} = json_response(conn, 422)
      end
    end
  end

  describe "POST /api/auth/login" do
    test "returns a session", %{conn: conn} do
      expect(AuthClientMock, :login, fn "user1@example.com", "password123" -> session() end)

      conn = post_json(conn, "/api/auth/login", @credentials)
      assert_session(json_response(conn, 200))
    end

    test "refuses wrong credentials", %{conn: conn} do
      expect(AuthClientMock, :login, fn _, _ -> refused("Invalid email or password") end)

      conn = post_json(conn, "/api/auth/login", @credentials)
      assert json_response(conn, 401) == %{"error" => "Invalid email or password"}
    end

    test "only takes JSON", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "text/plain")
        |> post("/api/auth/login", Jason.encode!(@credentials))

      assert %{"errors" => %{"body" => [_]}} = json_response(conn, 422)
    end
  end

  describe "POST /api/auth/refresh" do
    test "returns a new session", %{conn: conn} do
      expect(AuthClientMock, :refresh_token, fn "refresh" -> session() end)

      conn = post_json(conn, "/api/auth/refresh", %{refresh_token: "refresh"})
      assert_session(json_response(conn, 200))
    end

    test "refuses an invalid token", %{conn: conn} do
      expect(AuthClientMock, :refresh_token, fn _ -> refused("Token has expired") end)

      conn = post_json(conn, "/api/auth/refresh", %{refresh_token: "old"})
      assert json_response(conn, 401) == %{"error" => "Token has expired"}
    end
  end

  describe "GET /api/auth/validate" do
    test "returns the account of the token", %{conn: conn} do
      conn = conn |> sign_in() |> get("/api/auth/validate") |> assert_documented()

      assert %{"valid" => true, "user" => %{"email" => "user1@example.com"}} =
               json_response(conn, 200)
    end

    test "refuses anything but a valid token", %{conn: conn} do
      for header <- [nil, "Bearer garbage", "Bearer ", "token-1", "Bearer " <> <<255, 254>>] do
        conn = if header, do: put_req_header(conn, "authorization", header), else: conn
        conn = get(conn, "/api/auth/validate")
        assert json_response(conn, 401) == %{"error" => "unauthenticated"}
      end
    end
  end

  test "an outage of the auth service is not blamed on the user", %{conn: conn} do
    down = {:error, :auth_unavailable}
    expect(AuthClientMock, :register, fn _, _, _ -> down end)
    expect(AuthClientMock, :login, fn _, _ -> down end)
    expect(AuthClientMock, :refresh_token, fn _ -> down end)
    expect(AuthClientMock, :validate_token, fn _ -> down end)

    for conn <- [
          post_json(conn, "/api/auth/register", %{user: @credentials}),
          post_json(conn, "/api/auth/login", @credentials),
          post_json(conn, "/api/auth/refresh", %{refresh_token: "refresh"}),
          conn |> sign_in() |> get("/api/auth/validate")
        ] do
      assert json_response(conn, 503) == %{"error" => "The auth service is unavailable"}
    end
  end
end
