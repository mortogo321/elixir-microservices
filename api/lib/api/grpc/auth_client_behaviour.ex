defmodule Api.Grpc.AuthClientBehaviour do
  @moduledoc "What the API asks of the auth service. The tests use a mock of it."

  @typedoc "The service could not be reached, or it failed to answer."
  @type unavailable :: {:error, :auth_unavailable}

  @callback register(email :: String.t(), password :: String.t(), name :: String.t() | nil) ::
              {:ok, Auth.AuthResponse.t()} | unavailable()

  @callback login(email :: String.t(), password :: String.t()) ::
              {:ok, Auth.AuthResponse.t()} | unavailable()

  @callback refresh_token(refresh_token :: String.t()) ::
              {:ok, Auth.AuthResponse.t()} | unavailable()

  @callback validate_token(access_token :: String.t()) ::
              {:ok, Auth.ValidateTokenResponse.t()} | unavailable()
end
