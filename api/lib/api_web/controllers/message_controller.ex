defmodule ApiWeb.MessageController do
  use ApiWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias Api.Messages
  alias ApiWeb.Schemas.{Error, Id, MessageRequest, MessageResponse, MessagesResponse}

  action_fallback ApiWeb.FallbackController
  plug OpenApiSpex.Plug.CastAndValidate, render_error: ApiWeb.Plugs.RenderCastError

  @id [in: :path, type: Id, description: "Message ID", required: true]
  @bearer [%{"bearer" => []}]

  @auth_errors [
    unauthorized: {"Missing or invalid token", "application/json", Error},
    service_unavailable: {"The auth service is down", "application/json", Error}
  ]

  tags ["messages"]

  operation :index,
    summary: "List messages",
    description: "Returns the latest 50 messages (public)",
    responses: [ok: {"Messages list", "application/json", MessagesResponse}]

  def index(conn, _params), do: render(conn, :index, messages: Messages.list_messages())

  operation :show,
    summary: "Get a message",
    parameters: [id: @id],
    security: @bearer,
    responses:
      [
        ok: {"Message", "application/json", MessageResponse},
        not_found: {"Not found", "application/json", Error},
        unprocessable_entity: {"Invalid ID", "application/json", Error}
      ] ++ @auth_errors

  def show(conn, %{id: id}) do
    with {:ok, message} <- Messages.fetch_message(id), do: render(conn, :show, message: message)
  end

  operation :create,
    summary: "Create a message",
    security: @bearer,
    request_body: {"Message content", "application/json", MessageRequest, required: true},
    responses:
      [
        created: {"Message created", "application/json", MessageResponse},
        unprocessable_entity: {"Validation error", "application/json", Error}
      ] ++ @auth_errors

  def create(conn, _params) do
    %{message: %{content: content}} = OpenApiSpex.body_params(conn)

    with {:ok, message} <-
           Messages.create_message(conn.assigns.current_user.id, %{content: content}) do
      conn |> put_status(:created) |> render(:show, message: message)
    end
  end

  operation :update,
    summary: "Update a message",
    description: "Only the author can update a message",
    parameters: [id: @id],
    security: @bearer,
    request_body: {"Message content", "application/json", MessageRequest, required: true},
    responses:
      [
        ok: {"Message updated", "application/json", MessageResponse},
        forbidden: {"Not the author", "application/json", Error},
        not_found: {"Not found", "application/json", Error},
        unprocessable_entity: {"Validation error", "application/json", Error}
      ] ++ @auth_errors

  def update(conn, %{id: id}) do
    %{message: %{content: content}} = OpenApiSpex.body_params(conn)

    with {:ok, message} <- Messages.fetch_message(id),
         :ok <- authorize_author(conn, message, "You can only update your own messages"),
         {:ok, message} <- Messages.update_message(message, %{content: content}) do
      render(conn, :show, message: message)
    end
  end

  operation :delete,
    summary: "Delete a message",
    description: "Only the author can delete a message",
    parameters: [id: @id],
    security: @bearer,
    responses:
      [
        no_content: "Message deleted",
        forbidden: {"Not the author", "application/json", Error},
        not_found: {"Not found", "application/json", Error},
        unprocessable_entity: {"Invalid ID", "application/json", Error}
      ] ++ @auth_errors

  def delete(conn, %{id: id}) do
    with {:ok, message} <- Messages.fetch_message(id),
         :ok <- authorize_author(conn, message, "You can only delete your own messages"),
         {:ok, _message} <- Messages.delete_message(message) do
      send_resp(conn, :no_content, "")
    end
  end

  defp authorize_author(conn, message, refusal) do
    if message.user_id == conn.assigns.current_user.id,
      do: :ok,
      else: {:error, {:forbidden, refusal}}
  end
end
