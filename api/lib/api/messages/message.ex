defmodule Api.Messages.Message do
  @moduledoc false
  use Ecto.Schema
  import Ecto.Changeset

  alias Api.Accounts.User

  schema "messages" do
    field :content, :string
    belongs_to :user, User

    timestamps(type: :utc_datetime)
  end

  # The author is set by the server, never cast from the request
  def changeset(message, attrs) do
    message
    |> cast(attrs, [:content])
    |> validate_required([:content])
    |> validate_length(:content, max: 1000)
    # Postgres cannot store it
    |> validate_format(:content, ~r/\A[^\0]*\z/, message: "must not contain a NUL byte")
  end
end
