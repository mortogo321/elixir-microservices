# Deployment

No infrastructure is attached to this repository, and the deploy job in CI is a placeholder.
`docker/compose.production.yml` runs the release images on one host, and CI starts it for every
change. It is also the reference for running the images elsewhere.

## Start

```bash
make prod        # builds, starts and waits until every service is healthy
make smoke       # register, log in, post a message, receive the welcome mail
make prod-logs
make prod-down   # keeps the data; the volumes are postgres_data and rabbitmq_data
```

The first `make prod` writes random secrets to `docker/.env`, readable by you only and ignored by
Git. Keep this file: PostgreSQL and RabbitMQ store their password on the first start, and another
`JWT_SECRET_KEY` ends all sessions.

## Settings

Set these in `docker/.env`:

| Variable | Default | Purpose |
|----------|---------|---------|
| `POSTGRES_PASSWORD` | generated | |
| `RABBITMQ_PASS` | generated | |
| `SECRET_KEY_BASE` | generated | Signs the cookies of the API, at least 64 bytes |
| `JWT_SECRET_KEY` | generated | Signs the tokens of auth, at least 32 bytes |
| `POSTGRES_USER`, `RABBITMQ_USER` | `postgres`, `rabbitmq` | |
| `PHX_HOST` | `localhost` | Public host name of the API; it refuses WebSocket connections from pages on another host |
| `APP_URL` | `http://localhost:3000` | Public address of the web service, for the link in the mail |
| `ACCESS_TOKEN_TTL`, `REFRESH_TOKEN_TTL` | 3600, 604800 | Lifetime in seconds |

Outside of Compose the services also read `POSTGRES_HOST`, `POSTGRES_DB`, `POOL_SIZE` (auth, api),
`RABBITMQ_HOST` (auth, alert), `GRPC_PORT` (auth), `PORT`, `AUTH_GRPC_HOST`, `AUTH_GRPC_PORT` (api),
`SMTP_HOST`, `SMTP_PORT` (alert), and `PORT`, `API_URL` (web). In production a release does not start
when a required one is missing.

## Images

```bash
docker build --build-arg APP_NAME=auth -t auth -f docker/Dockerfile.elixir .   # also api, alert
docker build -t web web
```

The database of a service has to be migrated before the release starts. Compose does it in the
`command` of auth and api, elsewhere run it as a job:

```bash
bin/auth eval "Auth.Release.migrate()"
bin/api eval "Api.Release.migrate()"
```

This also creates the database if it is missing, so the user needs the right to do so, or an
existing database.

## Health checks

| Service | Check |
|---------|-------|
| web | `GET /health` on port 3000 |
| api | `GET /api/health` on port 4000; it stays up while auth is down |
| auth | TCP connect to port 50051 |
| alert | none, it has no port |

## Before real users arrive

- **HTTPS**: put a reverse proxy in front. Send `/socket` to the API with the WebSocket upgrade
  headers, and everything else to web, which passes `/api` on.
- **Mail**: replace Mailpit by a relay on the internal network. `alert` connects without TLS or a
  login, see `Alert.Mailer` in `alert/config/runtime.exs`.
- **CORS**: the allowed origins are in `api/lib/api_web/endpoint.ex` and `web/src/app.ts`.
- **gRPC**: the connection from api to auth is not encrypted, so keep port 50051 internal.
- **More than one API instance**: connect the nodes, or give Phoenix PubSub another adapter.
  Otherwise a WebSocket client only sees the messages that were posted to its own instance.
- **Upgrading PostgreSQL**: a new major version does not open the old volume. Dump and restore it.
