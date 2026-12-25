defmodule Api.FakeAuth do
  @moduledoc "Plays the auth service behind `Api.Grpc.AuthClientMock`."

  alias Api.Grpc.AuthClientMock

  @doc "The account with this id."
  def account(id \\ 1) do
    %Auth.User{
      id: id,
      email: "user#{id}@example.com",
      name: "User #{id}",
      created_at: "2026-01-02T03:04:05Z",
      updated_at: "2026-01-02T03:04:05Z"
    }
  end

  @doc "Makes `token-<id>` the access token of `account(id)`. No other token is valid."
  def accept_tokens do
    Mox.stub(AuthClientMock, :validate_token, fn
      "token-" <> id ->
        {:ok,
         %Auth.ValidateTokenResponse{valid: true, user: id |> String.to_integer() |> account()}}

      _other ->
        {:ok, %Auth.ValidateTokenResponse{valid: false, message: "Invalid token"}}
    end)

    :ok
  end
end
