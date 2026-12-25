defmodule Api.Accounts do
  @moduledoc """
  Sign-up, sign-in and the known users.

  The auth service owns the accounts. This database only has a copy of the id and name
  of every user who has made an authenticated request, for messages to refer to.
  """

  import Ecto.Query

  alias Api.Accounts.User
  alias Api.Repo

  @max_users 100

  def register(email, password, name), do: auth_client().register(email, password, name)
  def login(email, password), do: auth_client().login(email, password)
  def refresh(refresh_token), do: auth_client().refresh_token(refresh_token)

  @doc "Returns the account that an access token belongs to."
  @spec authenticate(String.t()) ::
          {:ok, Auth.User.t()} | {:error, :unauthenticated | :auth_unavailable}
  def authenticate(access_token) do
    case auth_client().validate_token(access_token) do
      {:ok, %{valid: true, user: account}} ->
        save_copy(account)
        {:ok, account}

      {:ok, _invalid} ->
        {:error, :unauthenticated}

      {:error, :auth_unavailable} = error ->
        error
    end
  end

  @doc "Returns the first #{@max_users} users."
  def list_users, do: Repo.all(from u in User, order_by: u.id, limit: @max_users)

  def fetch_user(id) do
    case Repo.get(User, id) do
      nil -> {:error, :not_found}
      user -> {:ok, user}
    end
  end

  defp save_copy(%{id: id, name: name}) do
    case Repo.get(User, id) do
      %User{name: ^name} ->
        :ok

      _missing_or_renamed ->
        Repo.insert!(%User{id: id, name: name},
          on_conflict: {:replace, [:name, :updated_at]},
          conflict_target: :id
        )
    end
  end

  defp auth_client, do: Application.fetch_env!(:api, :auth_client)
end
