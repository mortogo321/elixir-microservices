defmodule ApiWeb.FallbackController do
  @moduledoc "Turns the errors of the contexts into responses."

  use ApiWeb, :controller

  alias ApiWeb.ErrorJSON

  def call(conn, {:error, :unauthenticated}),
    do: respond(conn, :unauthorized, %{error: "unauthenticated"})

  def call(conn, {:error, {:forbidden, message}}),
    do: respond(conn, :forbidden, %{error: message})

  def call(conn, {:error, :not_found}),
    do: respond(conn, :not_found, ErrorJSON.render("404.json", %{}))

  def call(conn, {:error, :auth_unavailable}),
    do: respond(conn, :service_unavailable, %{error: "The auth service is unavailable"})

  def call(conn, {:error, %Ecto.Changeset{} = changeset}),
    do: respond(conn, :unprocessable_entity, ErrorJSON.changeset(changeset))

  defp respond(conn, status, body), do: conn |> put_status(status) |> json(body)
end
