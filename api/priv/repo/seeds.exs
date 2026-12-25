# Demo messages for local development, written by the demo accounts of the auth service.
# Safe to run again: nothing is added once there are messages.
#
#     mix run priv/repo/seeds.exs

alias Api.{Accounts, Messages}
alias GRPC.Client.Connection

# Signing in also copies the user to this database, for the messages to refer to
sign_in = fn email ->
  with {:ok, %{success: true, access_token: token}} <- Accounts.login(email, "password123"),
       {:ok, account} <- Accounts.authenticate(token),
       do: {:ok, account.id}
end

with [] <- Messages.list_messages(1),
     :ok <- Connection.await_ready(Api.Grpc.AuthClient),
     {:ok, demo} <- sign_in.("demo@example.com"),
     {:ok, admin} <- sign_in.("admin@example.com") do
  for {user_id, content} <- [
        {demo, "Hello, welcome to the chat!"},
        {admin, "Hi there! Thanks for having me."},
        {demo, "This is a demo of real-time messaging with Phoenix Channels."},
        {admin, "Pretty cool, right?"}
      ] do
    {:ok, _message} = Messages.create_message(user_id, %{content: content})
  end

  IO.puts("Added the demo messages")
else
  [_message] -> IO.puts("There are messages already, nothing to add")
  _no_session -> IO.puts("Skipped the demo messages: start and seed the auth service first")
end
