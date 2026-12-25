defmodule Auth.TokenTest do
  use ExUnit.Case, async: true

  alias Auth.Accounts.User
  alias Auth.Token

  @user %User{id: 42, email: "ann@example.com"}

  defp sign(claims, key \\ Application.fetch_env!(:auth, :jwt)[:secret_key], alg \\ "HS256") do
    {_, token} =
      key |> JOSE.JWK.from_oct() |> JOSE.JWT.sign(%{"alg" => alg}, claims) |> JOSE.JWS.compact()

    token
  end

  defp claims(overrides \\ %{}) do
    in_an_hour = System.system_time(:second) + 3600
    Map.merge(%{"sub" => "42", "type" => "access", "exp" => in_an_hour}, overrides)
  end

  defp encode(map), do: map |> Jason.encode!() |> Base.url_encode64(padding: false)

  test "a token is only valid as its own type" do
    {access, refresh, 3600} = Token.generate_tokens(@user)

    assert Token.validate_access_token(access) == {:ok, "42"}
    assert Token.validate_refresh_token(refresh) == {:ok, "42"}
    assert Token.validate_access_token(refresh) == {:error, :invalid_token}
    assert Token.validate_refresh_token(access) == {:error, :invalid_token}
  end

  test "an expired token is reported as such" do
    assert Token.validate_access_token(sign(claims())) == {:ok, "42"}

    expired = claims(%{"exp" => System.system_time(:second)})
    assert Token.validate_access_token(sign(expired)) == {:error, :token_expired}
  end

  test "a token with a changed payload is rejected" do
    [header, _payload, signature] = String.split(sign(claims()), ".")
    forged = Enum.join([header, encode(claims(%{"sub" => "1"})), signature], ".")

    assert Token.validate_access_token(forged) == {:error, :invalid_token}
  end

  test "only HS256 with our own key is accepted" do
    key = Application.fetch_env!(:auth, :jwt)[:secret_key]
    unsigned = encode(%{"alg" => "none"}) <> "." <> encode(claims()) <> "."

    for token <- [
          sign(claims(), "another_secret_key_that_is_long_enough"),
          sign(claims(), key, "HS512"),
          unsigned
        ] do
      assert Token.validate_access_token(token) == {:error, :invalid_token}
    end
  end

  test "anything that is not one of our tokens is rejected" do
    without_exp = Map.delete(claims(), "exp")

    for token <- ["", "garbage", "a.b.c", "e30.e30.", <<0, 255>>, sign(without_exp)] do
      assert Token.validate_access_token(token) == {:error, :invalid_token}
    end
  end
end
