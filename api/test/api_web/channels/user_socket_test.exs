defmodule ApiWeb.UserSocketTest do
  use ApiWeb.ChannelCase

  alias Api.Grpc.AuthClientMock
  alias ApiWeb.UserSocket

  test "connects the user of the token" do
    assert {:ok, socket} = connect(UserSocket, %{"token" => "token-7"})
    assert socket.assigns.current_user.id == 7
    assert UserSocket.id(socket) == "user_socket:7"
  end

  test "refuses to connect without a valid token" do
    for params <- [%{}, %{"token" => "garbage"}, %{"token" => %{"a" => "token-7"}}] do
      assert connect(UserSocket, params) == :error
    end
  end

  test "refuses to connect while the auth service is down" do
    Mox.expect(AuthClientMock, :validate_token, fn _ -> {:error, :auth_unavailable} end)
    assert connect(UserSocket, %{"token" => "token-7"}) == :error
  end
end
