# Development

## In Docker

```bash
make dev         # all services; the first start compiles everything
make dev-logs
make dev-down    # add `docker compose -f docker/compose.development.yml down -v` to drop the data
```

The source is mounted into the containers. Dependencies and build output live in volumes, apart from
those on your machine.

| Service | After a change |
|---------|----------------|
| web | Reloads at once (`bun --hot`) |
| api | Recompiles on the next request (`Phoenix.CodeReloader`) |
| auth, alert, shared | Restart: `docker compose -f docker/compose.development.yml restart auth` |

A restart also installs changed dependencies and runs new migrations.

## On your machine

Needs Elixir 1.20 with OTP 29, Bun 1.5, and a C compiler for bcrypt.

```bash
docker compose -f docker/compose.development.yml up -d postgres rabbitmq mailpit
make setup

(cd auth && mix ecto.setup && mix run --no-halt)    # each in its own terminal
(cd api && mix ecto.setup && mix phx.server)
(cd alert && mix run --no-halt)
(cd web && bun run dev)
```

Without any settings the services find each other on localhost. The variables they read, with their
defaults, are in `config/runtime.exs` of each service.

Start auth before seeding api: `mix ecto.setup` in api signs in as the demo accounts to write a few
messages, and skips this when auth is down. Both accounts, `demo@example.com` and
`admin@example.com`, have the password `password123`.

## Tests and checks

```bash
make -j4 lint
make -j4 test
make auth-test   # one service
make format
```

The tests need PostgreSQL (postgres / postgres) and RabbitMQ (guest / guest) on localhost. They
create their own databases, queues and exchanges.

| Service | What the tests run against |
|---------|----------------------------|
| auth | PostgreSQL, RabbitMQ, and its own gRPC server through the generated client |
| api | PostgreSQL, a mock of the auth client, and a fake gRPC server for the client itself |
| alert | RabbitMQ, including retries and the dead-letter queue |
| web | A fake API |

`make smoke` follows a sign-up through a running stack, development or production.

## The gRPC contract

`auth` serves it and `api` calls it. Each has its own copy of `priv/protos/auth.proto` and of the
module generated from it (`lib/*/grpc/auth.pb.ex`), so change both together.

## Useful commands

```bash
docker compose -f docker/compose.development.yml exec postgres psql -U postgres api_dev
docker compose -f docker/compose.development.yml exec api sh

cd api
mix ecto.gen.migration add_something
mix ecto.reset        # drops the development database and creates it again
mix coveralls         # tests with coverage
mix dialyzer
```
