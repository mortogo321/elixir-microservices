defmodule Api.Accounts.User do
  @moduledoc "The API's copy of a user. The id comes from the auth service."

  use Ecto.Schema

  @primary_key {:id, :id, autogenerate: false}
  schema "users" do
    field :name, :string

    timestamps(type: :utc_datetime)
  end
end
