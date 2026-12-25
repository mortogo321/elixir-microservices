defmodule Auth.GRPC.ServerTest do
  @moduledoc "Calls the running server over the network, the way the API does."

  use Auth.DataCase, async: false

  alias Auth.Proto.AuthService.Stub

  alias Auth.Proto.{
    AuthResponse,
    GetUserByEmailRequest,
    GetUserRequest,
    LoginRequest,
    RefreshTokenRequest,
    RegisterRequest,
    UserResponse,
    ValidateTokenRequest,
    ValidateTokenResponse
  }

  @registration %RegisterRequest{email: "ann@example.com", password: "password123", name: "Ann"}

  setup do
    {:ok, channel} =
      GRPC.Stub.connect("localhost:#{Application.fetch_env!(:auth, :grpc)[:port]}")

    on_exit(fn -> GRPC.Stub.disconnect(channel) end)
    %{channel: channel}
  end

  defp register(channel) do
    {:ok, %AuthResponse{success: true} = response} = Stub.register(channel, @registration)
    response
  end

  test "register signs the new user in", %{channel: channel} do
    response = register(channel)

    assert %{email: "ann@example.com", name: "Ann", id: id} = response.user
    assert {:ok, _, 0} = DateTime.from_iso8601(response.user.created_at)
    assert response.expires_in == 3600

    assert {:ok, %ValidateTokenResponse{valid: true, user: %{id: ^id, email: "ann@example.com"}}} =
             Stub.validate_token(channel, %ValidateTokenRequest{token: response.access_token})
  end

  test "register reports every invalid field", %{channel: channel} do
    assert {:ok, %AuthResponse{success: false, message: message, access_token: "", user: nil}} =
             Stub.register(channel, %RegisterRequest{email: "ann", password: "12345"})

    assert message ==
             "email: must be a valid address; password: should be at least 6 character(s)"
  end

  test "login checks the password", %{channel: channel} do
    %{user: %{id: id}} = register(channel)
    login = %LoginRequest{email: "ann@example.com", password: "password123"}

    assert {:ok, %AuthResponse{success: true, user: %{id: ^id}, access_token: token}} =
             Stub.login(channel, login)

    assert {:ok, %{valid: true}} =
             Stub.validate_token(channel, %ValidateTokenRequest{token: token})

    assert {:ok, %AuthResponse{success: false, message: "Invalid email or password", user: nil}} =
             Stub.login(channel, %{login | password: "wrong"})
  end

  test "a refresh token renews the session but does not open the API", %{channel: channel} do
    %{access_token: access, refresh_token: refresh} = register(channel)

    assert {:ok, %AuthResponse{success: true, access_token: renewed}} =
             Stub.refresh_token(channel, %RefreshTokenRequest{refresh_token: refresh})

    assert {:ok, %{valid: true}} =
             Stub.validate_token(channel, %ValidateTokenRequest{token: renewed})

    assert {:ok, %{valid: false, message: "Invalid token", user: nil}} =
             Stub.validate_token(channel, %ValidateTokenRequest{token: refresh})

    assert {:ok, %{success: false, message: "Invalid token"}} =
             Stub.refresh_token(channel, %RefreshTokenRequest{refresh_token: access})
  end

  test "the token of a deleted user is not valid", %{channel: channel} do
    %{access_token: token} = register(channel)
    Auth.Repo.delete_all(Auth.Accounts.User)

    assert {:ok, %{valid: false, message: "User not found"}} =
             Stub.validate_token(channel, %ValidateTokenRequest{token: token})
  end

  test "users are found by id and by e-mail", %{channel: channel} do
    %{user: user} = register(channel)

    assert {:ok, %UserResponse{success: true, user: ^user}} =
             Stub.get_user(channel, %GetUserRequest{user_id: user.id})

    assert {:ok, %UserResponse{success: true, user: ^user}} =
             Stub.get_user_by_email(channel, %GetUserByEmailRequest{email: user.email})

    assert {:ok, %UserResponse{success: false, message: "User not found", user: nil}} =
             Stub.get_user(channel, %GetUserRequest{user_id: 0})

    assert {:ok, %UserResponse{success: false, message: "User not found", user: nil}} =
             Stub.get_user_by_email(channel, %GetUserByEmailRequest{email: "bob@example.com"})
  end
end
