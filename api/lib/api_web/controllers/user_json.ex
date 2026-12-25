defmodule ApiWeb.UserJSON do
  @moduledoc "Renders users. Nobody but the user gets to see their e-mail address."

  def index(%{users: users}), do: %{users: Enum.map(users, &public/1)}
  def show(%{user: user}), do: %{user: public(user)}
  def me(%{account: account}), do: %{user: account(account)}

  @doc "What everybody may see of a user."
  def public(user), do: Map.take(user, [:id, :name])

  @doc "What users see of themselves, as the auth service returns it."
  def account(account), do: Map.take(account, [:id, :email, :name, :created_at, :updated_at])
end
