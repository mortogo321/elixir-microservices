defmodule Auth.AccountsTest do
  use Auth.DataCase, async: true

  import Ecto.Changeset, only: [traverse_errors: 2]

  alias Auth.Accounts
  alias Auth.Accounts.User
  alias Auth.Repo

  @valid %{email: "ann@example.com", password: "password123", name: "Ann"}

  defp errors(overrides) do
    {:error, changeset} = Accounts.create_user(Map.merge(@valid, overrides))
    traverse_errors(changeset, fn {message, _opts} -> message end)
  end

  describe "create_user/1" do
    test "stores a hash of the password, never the password" do
      assert {:ok, %User{password: nil} = user} = Accounts.create_user(@valid)
      assert %User{email: "ann@example.com", name: "Ann"} = Repo.get!(User, user.id)
      assert Bcrypt.verify_pass("password123", user.password_hash)
      refute inspect(user) =~ user.password_hash
    end

    test "requires an e-mail and a password" do
      assert %{email: ["can't be blank"], password: ["can't be blank"]} =
               errors(%{email: "", password: ""})

      assert %{password: ["can't be blank"]} = errors(%{password: nil})
    end

    test "rejects an invalid e-mail" do
      for email <- ["ann", "ann@", "@example.com", "ann @example.com", "ann\0@example.com"] do
        assert %{email: ["must be a valid address"]} = errors(%{email: email})
      end

      assert %{email: [_]} = errors(%{email: String.duplicate("a", 160) <> "@example.com"})
    end

    test "rejects a password that bcrypt would cut short" do
      assert {:ok, _} = Accounts.create_user(%{@valid | password: String.duplicate("a", 72)})

      assert %{password: [_]} = errors(%{password: "12345"})
      assert %{password: [_]} = errors(%{password: String.duplicate("a", 73)})
      # 25 characters, but 75 bytes
      assert %{password: [_]} = errors(%{password: String.duplicate("€", 25)})
      assert %{password: [_]} = errors(%{password: "secret\0ignored"})
    end

    test "rejects a name that Postgres cannot store" do
      assert %{name: [_]} = errors(%{name: "An\0n"})
      assert %{name: [_]} = errors(%{name: String.duplicate("a", 161)})
    end

    test "rejects an e-mail that is already registered" do
      {:ok, _} = Accounts.create_user(@valid)
      assert %{email: ["has already been taken"]} = errors(%{})
    end
  end

  describe "authenticate_user/2" do
    setup do
      {:ok, user} = Accounts.create_user(@valid)
      %{user: user}
    end

    test "returns the user for the right password", %{user: user} do
      assert {:ok, %User{id: id}} = Accounts.authenticate_user(@valid.email, @valid.password)
      assert id == user.id
    end

    test "does not tell an unknown address from a wrong password" do
      for {email, password} <- [
            {@valid.email, "wrong"},
            {@valid.email, ""},
            {"bob@example.com", @valid.password},
            {"ann\0@example.com", @valid.password}
          ] do
        assert Accounts.authenticate_user(email, password) == {:error, :invalid_credentials}
      end
    end

    test "refuses a user without a password" do
      Repo.insert!(%User{email: "legacy@example.com"})

      assert Accounts.authenticate_user("legacy@example.com", "") ==
               {:error, :invalid_credentials}
    end
  end
end
