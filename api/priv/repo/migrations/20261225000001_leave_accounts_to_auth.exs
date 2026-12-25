defmodule Api.Repo.Migrations.LeaveAccountsToAuth do
  use Ecto.Migration

  # Accounts live in the auth service. Users keep the id they have there, and their name.
  def change do
    drop unique_index(:users, [:email])

    alter table(:users) do
      remove :email, :string
      remove :password_hash, :string
    end

    # Messages are read in the order of their id
    drop index(:messages, [:inserted_at])
  end
end
