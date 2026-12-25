# Elixir Microservices Demo

[![CI](https://github.com/mortogo321/elixir-microservices/actions/workflows/ci.yml/badge.svg)](https://github.com/mortogo321/elixir-microservices/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Elixir 1.20](https://img.shields.io/badge/Elixir-1.20-purple.svg)](https://elixir-lang.org)
[![Phoenix 1.8](https://img.shields.io/badge/Phoenix-1.8-orange.svg)](https://phoenixframework.org)
[![Bun 1.5](https://img.shields.io/badge/Bun-1.5-black.svg)](https://bun.sh)

Event-driven microservices with Elixir, Phoenix, gRPC, RabbitMQ and Bun.

## Architecture

```
┌─────────────┐      ┌─────────────┐      ┌─────────────┐
│     Web     │─────▶│     API     │─────▶│    Auth     │
│  Bun :3000  │ HTTP │Phoenix :4000│ gRPC │   :50051    │
└─────────────┘      └──────┬──────┘      └──┬───────┬──┘
                            │                │       │ user.signup
                            ▼                ▼       ▼
                     ┌─────────────────────────┐ ┌───────────┐
                     │       PostgreSQL        │ │ RabbitMQ  │
                     │ one database per service│ │           │
                     └─────────────────────────┘ └─────┬─────┘
                                                       ▼
                                                 ┌───────────┐      ┌───────────┐
                                                 │   Alert   │─────▶│  Mailpit  │
                                                 │ consumer  │ SMTP │   :8025   │
                                                 └───────────┘      └───────────┘
```

| Service | What it does |
|---------|--------------|
| `web` | Gateway in front of the API, with register, login and profile pages (Elysia) |
| `api` | REST API and WebSocket channels for messages (Phoenix) |
| `auth` | Owns the accounts and passwords, issues and checks the JWTs (gRPC server) |
| `alert` | Sends the welcome mail for every `user.signup` event (AMQP consumer) |
| `shared` | Small Elixir library that the services depend on |

- **Only auth stores passwords and e-mail addresses.** The API asks it to check every token, and
  keeps no more than the id and name of its users.
- **Failures stay contained.** Without auth the API answers 503 and recovers by itself; without
  RabbitMQ a sign-up still succeeds.
- **A broken mail server loses no mail.** Alert retries with a growing delay, then moves the event
  to a dead-letter queue.

[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) explains the flows in detail.

## Quick start

Needs Docker with Compose, and `make`.

```bash
make dev      # the first start compiles everything, which takes a few minutes
```

| | |
|---|---|
| Web | http://localhost:3000 |
| Swagger UI of the API | http://localhost:4000/swaggerui |
| Swagger UI of the gateway | http://localhost:3000/swagger |
| Phoenix LiveDashboard | http://localhost:4000/dev/dashboard |
| Mailpit | http://localhost:8025 |
| RabbitMQ | http://localhost:15672 (guest / guest) |

Sign in as `demo@example.com` with `password123`, or register and read the welcome mail in Mailpit.

To run the release images instead, with secrets generated into `docker/.env`:

```bash
make dev-down # both stacks use the same ports
make prod
make smoke    # follows one sign-up through all services
```

Coming from an older checkout? PostgreSQL 19 does not open a version 17 volume.
`docker compose -f docker/compose.development.yml down -v` deletes the old one, including its data.

## Development

```bash
make setup    # dependencies of all services
make lint     # formatting, compiler warnings, Credo, Biome, types
make test     # needs PostgreSQL and RabbitMQ on localhost, see docs/DEVELOPMENT.md
```

CI runs the same commands, then builds the images, starts the production stack and runs the smoke
test against it. The deploy job is a placeholder: no infrastructure is attached to this repository.

```
├── api/       # Phoenix REST API and channels
├── auth/      # gRPC auth service
├── alert/     # RabbitMQ consumer
├── web/       # Bun gateway and pages
├── shared/    # Shared Elixir library
├── docker/    # Dockerfile of the Elixir services, Compose files
├── docs/      # API, architecture, development, deployment
└── scripts/   # Smoke test
```

## Documentation

- [API reference](docs/API.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Development](docs/DEVELOPMENT.md)
- [Deployment](docs/DEPLOYMENT.md)

## License

MIT, see [LICENSE](LICENSE).
