# Demo accounts for local development. Safe to run again: existing accounts are left alone.
#
#     mix run --no-start priv/repo/seeds.exs

alias Auth.Accounts

{:ok, _, _} =
  Ecto.Migrator.with_repo(Auth.Repo, fn _repo ->
    for {email, name} <- [{"demo@example.com", "Demo User"}, {"admin@example.com", "Admin User"}],
        is_nil(Accounts.get_user_by_email(email)) do
      {:ok, _user} = Accounts.create_user(%{email: email, name: name, password: "password123"})
      IO.puts("Created #{email} / password123")
    end
  end)
