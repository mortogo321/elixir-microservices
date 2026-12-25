defmodule ApiWeb.AuthController do
  use ApiWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Api.Accounts

  alias ApiWeb.Schemas.{
    Error,
    LoginRequest,
    RefreshRequest,
    RegisterRequest,
    SessionResponse,
    ValidateResponse
  }

  action_fallback ApiWeb.FallbackController
  plug OpenApiSpex.Plug.CastAndValidate, render_error: ApiWeb.Plugs.RenderCastError

  tags ["auth"]

  operation :register,
    summary: "Register a new user",
    description: "Creates an account in the auth service and signs the user in",
    request_body: {"User registration", "application/json", RegisterRequest, required: true},
    responses: [
      created: {"Session", "application/json", SessionResponse},
      unprocessable_entity: {"Validation error", "application/json", Error},
      service_unavailable: {"The auth service is down", "application/json", Error}
    ]

  def register(conn, _params) do
    %{user: user} = OpenApiSpex.body_params(conn)

    user.email
    |> Accounts.register(user.password, user[:name])
    |> respond(conn, :created, :unprocessable_entity)
  end

  operation :login,
    summary: "Login",
    request_body: {"Login credentials", "application/json", LoginRequest, required: true},
    responses: [
      ok: {"Session", "application/json", SessionResponse},
      unauthorized: {"Invalid credentials", "application/json", Error},
      unprocessable_entity: {"Validation error", "application/json", Error},
      service_unavailable: {"The auth service is down", "application/json", Error}
    ]

  def login(conn, _params) do
    %{email: email, password: password} = OpenApiSpex.body_params(conn)

    email
    |> Accounts.login(password)
    |> respond(conn, :ok, :unauthorized)
  end

  operation :refresh,
    summary: "Refresh the session",
    description: "Exchanges a refresh token for a new pair of tokens",
    request_body: {"Refresh token", "application/json", RefreshRequest, required: true},
    responses: [
      ok: {"Session", "application/json", SessionResponse},
      unauthorized: {"Invalid refresh token", "application/json", Error},
      unprocessable_entity: {"Validation error", "application/json", Error},
      service_unavailable: {"The auth service is down", "application/json", Error}
    ]

  def refresh(conn, _params) do
    %{refresh_token: refresh_token} = OpenApiSpex.body_params(conn)

    refresh_token
    |> Accounts.refresh()
    |> respond(conn, :ok, :unauthorized)
  end

  operation :validate,
    summary: "Validate an access token",
    security: [%{"bearer" => []}],
    responses: [
      ok: {"The token is valid", "application/json", ValidateResponse},
      unauthorized: {"Missing or invalid token", "application/json", Error},
      service_unavailable: {"The auth service is down", "application/json", Error}
    ]

  def validate(conn, _params), do: render(conn, :validate, account: conn.assigns.current_user)

  defp respond({:ok, %{success: true} = response}, conn, status, _refused) do
    conn |> put_status(status) |> render(:session, response: response)
  end

  defp respond({:ok, %{message: message}}, conn, _status, refused) do
    conn |> put_status(refused) |> json(%{error: message})
  end

  defp respond({:error, _reason} = error, _conn, _status, _refused), do: error
end
