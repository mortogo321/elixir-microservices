defmodule ApiWeb.ConnCase do
  @moduledoc "For tests that make requests. `Api.FakeAuth` knows the users."

  use ExUnit.CaseTemplate

  import Phoenix.ConnTest
  import Plug.Conn

  @endpoint ApiWeb.Endpoint

  using do
    quote do
      import ApiWeb.ConnCase
      import Phoenix.ConnTest
      import Plug.Conn

      @endpoint ApiWeb.Endpoint
    end
  end

  setup do
    Api.DataCase.setup_sandbox()
    Api.FakeAuth.accept_tokens()
    {:ok, conn: build_conn()}
  end

  @doc "Makes the requests as the user with this id."
  def sign_in(conn, id \\ 1), do: put_req_header(conn, "authorization", "Bearer token-#{id}")

  @doc "Checks the response against the OpenAPI documentation of its route."
  def assert_documented(conn) do
    %{plug: controller, plug_opts: action} =
      Phoenix.Router.route_info(ApiWeb.Router, conn.method, conn.request_path, conn.host)

    OpenApiSpex.TestAssertions.assert_operation_response(conn, "#{inspect(controller)}.#{action}")
  end

  @doc "Sends `body` as JSON, through the parser of the endpoint."
  def request_json(conn, method, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> dispatch(@endpoint, method, path, Jason.encode!(body))
  end
end
