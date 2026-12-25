defmodule ApiWeb.UserController do
  use ApiWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Api.Accounts
  alias ApiWeb.Schemas.{AccountResponse, Error, Id, UserResponse, UsersResponse}

  action_fallback ApiWeb.FallbackController
  plug OpenApiSpex.Plug.CastAndValidate, render_error: ApiWeb.Plugs.RenderCastError

  @auth_errors [
    unauthorized: {"Missing or invalid token", "application/json", Error},
    service_unavailable: {"The auth service is down", "application/json", Error}
  ]

  tags ["users"]
  security [%{"bearer" => []}]

  operation :me,
    summary: "Get the current user",
    responses:
      [
        ok: {"Current user", "application/json", AccountResponse}
      ] ++ @auth_errors

  def me(conn, _params), do: render(conn, :me, account: conn.assigns.current_user)

  operation :index,
    summary: "List users",
    description: "Returns the first 100 users who have made an authenticated request",
    responses:
      [
        ok: {"Users list", "application/json", UsersResponse}
      ] ++ @auth_errors

  def index(conn, _params), do: render(conn, :index, users: Accounts.list_users())

  operation :show,
    summary: "Get a user",
    parameters: [id: [in: :path, type: Id, description: "User ID", required: true]],
    responses:
      [
        ok: {"User", "application/json", UserResponse},
        not_found: {"Not found", "application/json", Error},
        unprocessable_entity: {"Invalid ID", "application/json", Error}
      ] ++ @auth_errors

  def show(conn, %{id: id}) do
    with {:ok, user} <- Accounts.fetch_user(id), do: render(conn, :show, user: user)
  end
end
