defmodule ApiWeb.HealthController do
  use ApiWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias ApiWeb.Schemas.HealthResponse

  tags ["health"]

  operation :index,
    summary: "Health check",
    responses: [ok: {"The API is up", "application/json", HealthResponse}]

  def index(conn, _params) do
    json(conn, %{status: "ok", timestamp: DateTime.utc_now(), service: "elixir-api"})
  end
end
