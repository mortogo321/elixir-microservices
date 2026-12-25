defmodule Auth.Token do
  @moduledoc """
  Signs and verifies the JWTs of the auth service (HS256).

  Access and refresh tokens are signed with the same key, so every check names the
  type it expects: a refresh token must never work as an access token.
  """

  alias Auth.Accounts.User

  @type reason :: :token_expired | :invalid_token

  @doc "Returns `{access_token, refresh_token, access_ttl_in_seconds}`."
  @spec generate_tokens(User.t()) :: {String.t(), String.t(), pos_integer()}
  def generate_tokens(user) do
    config = Application.fetch_env!(:auth, :jwt)

    {
      sign(user, "access", config[:access_token_ttl]),
      sign(user, "refresh", config[:refresh_token_ttl]),
      config[:access_token_ttl]
    }
  end

  @doc "Returns the user id of a valid access token."
  @spec validate_access_token(String.t()) :: {:ok, String.t()} | {:error, reason()}
  def validate_access_token(token), do: validate(token, "access")

  @doc "Returns the user id of a valid refresh token."
  @spec validate_refresh_token(String.t()) :: {:ok, String.t()} | {:error, reason()}
  def validate_refresh_token(token), do: validate(token, "refresh")

  defp validate(token, type) do
    case JOSE.JWT.verify_strict(jwk(), ["HS256"], token) do
      {true, %JOSE.JWT{fields: %{"type" => ^type, "sub" => user_id, "exp" => exp}}, _jws} ->
        if exp > System.system_time(:second), do: {:ok, user_id}, else: {:error, :token_expired}

      # Bad signature, other algorithm, wrong type, or not a JWT at all
      _other ->
        {:error, :invalid_token}
    end
  end

  defp sign(user, type, ttl) do
    now = System.system_time(:second)

    claims = %{
      "sub" => to_string(user.id),
      "email" => user.email,
      "type" => type,
      "iat" => now,
      "exp" => now + ttl
    }

    {_, token} = jwk() |> JOSE.JWT.sign(%{"alg" => "HS256"}, claims) |> JOSE.JWS.compact()
    token
  end

  defp jwk,
    do: :auth |> Application.fetch_env!(:jwt) |> Access.get(:secret_key) |> JOSE.JWK.from_oct()
end
