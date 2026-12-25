defmodule ApiWeb.AuthJSON do
  @moduledoc false

  alias ApiWeb.UserJSON

  def session(%{response: response}) do
    response
    |> Map.take([:access_token, :refresh_token, :expires_in])
    |> Map.put(:user, UserJSON.account(response.user))
  end

  def validate(%{account: account}), do: %{valid: true, user: UserJSON.account(account)}
end
