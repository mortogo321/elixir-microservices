defmodule SharedTest do
  use ExUnit.Case, async: true

  doctest Shared.DateTime
  doctest Shared.Utils

  describe "Shared.DateTime" do
    test "to_iso8601/1 marks a naive timestamp, as Ecto returns it, as UTC" do
      assert Shared.DateTime.to_iso8601(~N[2024-01-15 10:30:00]) == "2024-01-15T10:30:00Z"
      assert Shared.DateTime.to_iso8601(nil) == nil
    end

    test "now_iso8601/0 can be parsed back" do
      assert {:ok, %DateTime{}} = Shared.DateTime.from_iso8601(Shared.DateTime.now_iso8601())
    end

    test "from_iso8601/1 returns an error for anything that is not a timestamp" do
      assert {:error, :invalid_format} = Shared.DateTime.from_iso8601("yesterday")

      assert_raise ArgumentError, "Invalid ISO8601: invalid_format", fn ->
        Shared.DateTime.from_iso8601!("yesterday")
      end
    end
  end

  test "Shared.JSON decodes what it encodes, with string keys" do
    assert %{id: 1} |> Shared.JSON.encode!() |> Shared.JSON.decode() == {:ok, %{"id" => 1}}
  end
end
