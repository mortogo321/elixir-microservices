defmodule ApiWeb.Schemas do
  @moduledoc "The OpenAPI schemas. Requests are validated against them."

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule Id do
    @moduledoc false
    # The range of a Postgres bigint
    OpenApiSpex.schema(%{
      title: "Id",
      type: :integer,
      minimum: 1,
      maximum: 9_223_372_036_854_775_807
    })
  end

  defmodule User do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "User",
      description: "What everybody may see of a user",
      type: :object,
      properties: %{
        id: Id,
        name: %Schema{type: :string, nullable: true}
      },
      required: [:id, :name],
      example: %{id: 1, name: "Demo User"}
    })
  end

  defmodule Account do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "Account",
      description: "What users see of themselves",
      type: :object,
      properties: %{
        id: Id,
        email: %Schema{type: :string, format: :email},
        name: %Schema{type: :string},
        created_at: %Schema{type: :string, format: :"date-time"},
        updated_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :email, :name, :created_at, :updated_at],
      example: %{
        id: 1,
        email: "demo@example.com",
        name: "Demo User",
        created_at: "2026-01-01T00:00:00Z",
        updated_at: "2026-01-01T00:00:00Z"
      }
    })
  end

  defmodule RegisterRequest do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "RegisterRequest",
      type: :object,
      properties: %{
        user: %Schema{
          type: :object,
          properties: %{
            email: %Schema{type: :string, format: :email},
            password: %Schema{type: :string, minLength: 6, description: "At most 72 bytes"},
            name: %Schema{type: :string, nullable: true}
          },
          required: [:email, :password]
        }
      },
      required: [:user],
      example: %{
        user: %{email: "user@example.com", password: "password123", name: "John Doe"}
      }
    })
  end

  defmodule LoginRequest do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "LoginRequest",
      type: :object,
      properties: %{
        email: %Schema{type: :string, format: :email},
        password: %Schema{type: :string}
      },
      required: [:email, :password],
      example: %{email: "demo@example.com", password: "password123"}
    })
  end

  defmodule RefreshRequest do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "RefreshRequest",
      type: :object,
      properties: %{refresh_token: %Schema{type: :string}},
      required: [:refresh_token]
    })
  end

  defmodule SessionResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "SessionResponse",
      type: :object,
      properties: %{
        user: Account,
        access_token: %Schema{type: :string, description: "JWT for the Authorization header"},
        refresh_token: %Schema{type: :string, description: "JWT that renews the session"},
        expires_in: %Schema{type: :integer, description: "Seconds until access_token expires"}
      },
      required: [:user, :access_token, :refresh_token, :expires_in]
    })
  end

  defmodule ValidateResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "ValidateResponse",
      type: :object,
      properties: %{valid: %Schema{type: :boolean}, user: Account},
      required: [:valid, :user]
    })
  end

  defmodule AccountResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "AccountResponse",
      type: :object,
      properties: %{user: Account},
      required: [:user]
    })
  end

  defmodule UserResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "UserResponse",
      type: :object,
      properties: %{user: User},
      required: [:user]
    })
  end

  defmodule UsersResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "UsersResponse",
      type: :object,
      properties: %{users: %Schema{type: :array, items: User}},
      required: [:users]
    })
  end

  defmodule Message do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "Message",
      type: :object,
      properties: %{
        id: Id,
        content: %Schema{type: :string},
        user: User,
        inserted_at: %Schema{type: :string, format: :"date-time"},
        updated_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :content, :user, :inserted_at, :updated_at]
    })
  end

  defmodule MessageRequest do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "MessageRequest",
      type: :object,
      properties: %{
        message: %Schema{
          type: :object,
          properties: %{content: %Schema{type: :string, minLength: 1, maxLength: 1000}},
          required: [:content]
        }
      },
      required: [:message],
      example: %{message: %{content: "Hello, world!"}}
    })
  end

  defmodule MessageResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "MessageResponse",
      type: :object,
      properties: %{message: Message},
      required: [:message]
    })
  end

  defmodule MessagesResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "MessagesResponse",
      type: :object,
      properties: %{messages: %Schema{type: :array, items: Message}},
      required: [:messages]
    })
  end

  defmodule Error do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "Error",
      description: "Either a message, or the errors per field",
      type: :object,
      properties: %{
        error: %Schema{type: :string},
        errors: %Schema{type: :object}
      }
    })
  end

  defmodule HealthResponse do
    @moduledoc false
    OpenApiSpex.schema(%{
      title: "HealthResponse",
      type: :object,
      properties: %{
        status: %Schema{type: :string},
        timestamp: %Schema{type: :string, format: :"date-time"},
        service: %Schema{type: :string}
      },
      required: [:status, :timestamp, :service],
      example: %{status: "ok", timestamp: "2026-01-01T00:00:00Z", service: "elixir-api"}
    })
  end
end
