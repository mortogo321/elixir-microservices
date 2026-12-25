defmodule Auth.GRPC.Server do
  @moduledoc """
  gRPC server implementation for AuthService.

  Uses grpc_server 1.x stream-based API: every RPC (even unary) is a
  `GRPC.Stream` pipeline terminated with `run/1`.
  """

  use GRPC.Server, service: Auth.Proto.AuthService.Service

  alias Auth.Accounts
  alias Auth.Events.Publisher
  alias Auth.Proto.{AuthResponse, User, UserResponse, ValidateTokenResponse}
  alias Auth.Token

  def register(request, materializer), do: unary(request, materializer, &do_register/1)
  def login(request, materializer), do: unary(request, materializer, &do_login/1)
  def validate_token(request, materializer), do: unary(request, materializer, &do_validate/1)
  def refresh_token(request, materializer), do: unary(request, materializer, &do_refresh/1)
  def get_user(request, materializer), do: unary(request, materializer, &do_get_user/1)

  def get_user_by_email(request, materializer),
    do: unary(request, materializer, &do_get_user_by_email/1)

  defp unary(request, materializer, handler) do
    request
    |> GRPC.Stream.unary(materializer: materializer)
    |> GRPC.Stream.map(handler)
    |> GRPC.Stream.run()
  end

  # Handlers (request -> response, executed inside the stream)

  defp do_register(request) do
    attrs = %{email: request.email, password: request.password, name: request.name}

    case Accounts.create_user(attrs) do
      {:ok, user} ->
        Publisher.publish_user_signup(user)
        signed_in(user, "User registered successfully")

      {:error, changeset} ->
        %AuthResponse{success: false, message: format_errors(changeset)}
    end
  end

  defp do_login(request) do
    case Accounts.authenticate_user(request.email, request.password) do
      {:ok, user} ->
        signed_in(user, "Login successful")

      {:error, :invalid_credentials} ->
        %AuthResponse{success: false, message: "Invalid email or password"}
    end
  end

  defp do_validate(request) do
    with {:ok, user_id} <- Token.validate_access_token(request.token),
         {:ok, user} <- fetch_user(user_id) do
      %ValidateTokenResponse{valid: true, message: "Token is valid", user: user_to_proto(user)}
    else
      {:error, reason} -> %ValidateTokenResponse{valid: false, message: message(reason)}
    end
  end

  defp do_refresh(request) do
    with {:ok, user_id} <- Token.validate_refresh_token(request.refresh_token),
         {:ok, user} <- fetch_user(user_id) do
      signed_in(user, "Token refreshed successfully")
    else
      {:error, reason} -> %AuthResponse{success: false, message: message(reason)}
    end
  end

  defp do_get_user(request), do: request.user_id |> fetch_user() |> user_response()

  defp do_get_user_by_email(request),
    do: request.email |> Accounts.get_user_by_email() |> found() |> user_response()

  # Helpers

  defp fetch_user(id), do: id |> Accounts.get_user() |> found()

  defp found(nil), do: {:error, :user_not_found}
  defp found(user), do: {:ok, user}

  defp user_response({:ok, user}),
    do: %UserResponse{success: true, message: "User found", user: user_to_proto(user)}

  defp user_response({:error, reason}),
    do: %UserResponse{success: false, message: message(reason)}

  defp signed_in(user, message) do
    {access_token, refresh_token, expires_in} = Token.generate_tokens(user)

    %AuthResponse{
      success: true,
      message: message,
      user: user_to_proto(user),
      access_token: access_token,
      refresh_token: refresh_token,
      expires_in: expires_in
    }
  end

  defp message(:token_expired), do: "Token has expired"
  defp message(:invalid_token), do: "Invalid token"
  defp message(:user_not_found), do: "User not found"

  defp user_to_proto(user) do
    %User{
      id: user.id,
      email: user.email,
      name: user.name || "",
      created_at: Shared.DateTime.to_iso8601(user.inserted_at),
      updated_at: Shared.DateTime.to_iso8601(user.updated_at)
    }
  end

  defp format_errors(changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(fn {msg, opts} ->
      Enum.reduce(opts, msg, fn {key, value}, acc ->
        String.replace(acc, "%{#{key}}", to_string(value))
      end)
    end)
    |> Enum.sort()
    |> Enum.map_join("; ", fn {field, messages} -> "#{field}: #{Enum.join(messages, ", ")}" end)
  end
end
