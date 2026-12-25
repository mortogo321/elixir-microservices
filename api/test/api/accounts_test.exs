defmodule Api.AccountsTest do
  use Api.DataCase

  import Mox

  alias Api.{Accounts, FakeAuth, Repo}
  alias Api.Accounts.User
  alias Api.Grpc.AuthClientMock

  setup :verify_on_exit!

  defp authenticate(reply) do
    expect(AuthClientMock, :validate_token, fn "token" -> reply end)
    Accounts.authenticate("token")
  end

  defp valid(account), do: {:ok, %Auth.ValidateTokenResponse{valid: true, user: account}}

  describe "authenticate/1" do
    test "returns the account and keeps a copy of its id and name" do
      account = FakeAuth.account(7)

      assert authenticate(valid(account)) == {:ok, account}
      assert [%User{id: 7, name: "User 7"}] = Repo.all(User)
    end

    test "writes the copy again only when the name has changed" do
      account = FakeAuth.account()
      long_ago = ~U[2026-01-01 00:00:00Z]

      {:ok, _} = authenticate(valid(account))
      Repo.update_all(User, set: [updated_at: long_ago])

      {:ok, _} = authenticate(valid(account))
      assert %User{updated_at: ^long_ago} = Repo.get!(User, account.id)

      {:ok, _} = authenticate(valid(%{account | name: "Renamed"}))
      assert %User{name: "Renamed", updated_at: updated_at} = Repo.get!(User, account.id)
      assert DateTime.after?(updated_at, long_ago)
    end

    test "refuses an invalid token" do
      assert authenticate({:ok, %Auth.ValidateTokenResponse{valid: false}}) ==
               {:error, :unauthenticated}

      assert Repo.all(User) == []
    end

    test "does not take an outage for an invalid token" do
      assert authenticate({:error, :auth_unavailable}) == {:error, :auth_unavailable}
    end
  end

  test "list_users/0 returns the first 100 users" do
    now = DateTime.utc_now(:second)
    users = for id <- 101..1//-1, do: %{id: id, name: "x", inserted_at: now, updated_at: now}
    Repo.insert_all(User, users)

    assert Enum.map(Accounts.list_users(), & &1.id) == Enum.to_list(1..100)
  end

  test "fetch_user/1 finds a user by id" do
    Repo.insert!(%User{id: 7, name: "Ann"})

    assert {:ok, %User{name: "Ann"}} = Accounts.fetch_user(7)
    assert Accounts.fetch_user(8) == {:error, :not_found}
  end
end
