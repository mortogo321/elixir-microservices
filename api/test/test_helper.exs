Mox.defmock(Api.Grpc.AuthClientMock, for: Api.Grpc.AuthClientBehaviour)

ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(Api.Repo, :manual)
