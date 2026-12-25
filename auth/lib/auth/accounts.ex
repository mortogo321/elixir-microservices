defmodule Auth.Accounts do
  @moduledoc """
  The user accounts. This service is the only one that stores passwords.
  """

  alias Auth.Accounts.User
  alias Auth.Repo

  def get_user(id), do: Repo.get(User, id)

  def get_user_by_email(email) do
    # Postgres raises on a NUL byte, and no stored address has one
    if String.contains?(email, "\0"), do: nil, else: Repo.get_by(User, email: email)
  end

  def create_user(attrs) do
    %User{}
    |> User.changeset(attrs)
    |> Repo.insert()
  end

  def authenticate_user(email, password) do
    with %User{password_hash: hash} = user when is_binary(hash) <- get_user_by_email(email),
         true <- Bcrypt.verify_pass(password, hash) do
      {:ok, user}
    else
      false ->
        {:error, :invalid_credentials}

      _no_user ->
        # Spend the same time as for a real user, so timing does not reveal which addresses exist
        Bcrypt.no_user_verify()
        {:error, :invalid_credentials}
    end
  end
end
