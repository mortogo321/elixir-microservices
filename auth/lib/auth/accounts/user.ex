defmodule Auth.Accounts.User do
  @moduledoc false

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  schema "users" do
    field(:email, :string)
    field(:name, :string)
    field(:password, :string, virtual: true, redact: true)
    field(:password_hash, :string, redact: true)

    timestamps(type: :utc_datetime)
  end

  def changeset(user, attrs) do
    user
    |> cast(attrs, [:email, :name, :password])
    |> validate_required([:email, :password])
    |> validate_format(:email, ~r/^[^\s@\0]+@[^\s@\0]+$/, message: "must be a valid address")
    |> validate_length(:email, max: 160)
    |> validate_length(:name, max: 160)
    |> validate_length(:password, min: 6)
    # bcrypt reads at most 72 bytes and stops at the first NUL byte, without an error
    |> validate_length(:password, max: 72, count: :bytes)
    |> reject_nul_bytes([:name, :password])
    |> unique_constraint(:email)
    |> put_password_hash()
  end

  defp reject_nul_bytes(changeset, fields) do
    Enum.reduce(fields, changeset, fn field, changeset ->
      validate_format(changeset, field, ~r/\A[^\0]*\z/, message: "must not contain a NUL byte")
    end)
  end

  defp put_password_hash(
         %Ecto.Changeset{valid?: true, changes: %{password: password}} = changeset
       ) do
    change(changeset, password_hash: Bcrypt.hash_pwd_salt(password), password: nil)
  end

  defp put_password_hash(changeset), do: changeset
end
