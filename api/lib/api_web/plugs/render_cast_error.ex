defmodule ApiWeb.Plugs.RenderCastError do
  @moduledoc "Answers a request that does not match its OpenAPI schema with the errors per field."

  @behaviour Plug

  import Phoenix.Controller, only: [json: 2]
  import Plug.Conn, only: [put_status: 2]

  @impl true
  def init(errors), do: errors

  @impl true
  def call(conn, errors) do
    conn
    |> put_status(:unprocessable_entity)
    |> json(%{errors: Enum.group_by(errors, &field/1, &to_string/1)})
  end

  # The path of a field looks like [:message, :content]
  defp field(%{path: []}), do: "body"
  defp field(%{path: path}), do: path |> List.last() |> to_string()
end
