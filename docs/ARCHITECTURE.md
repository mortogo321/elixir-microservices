# Architecture

The [README](../README.md) shows how the services connect. This page explains how they work together.

## Who owns what

| Service | Data | Talks to |
|---------|------|----------|
| `web` | none | `api` over HTTP |
| `api` | messages; id and name of their authors | `auth` over gRPC |
| `auth` | accounts: e-mail, name, password hash | RabbitMQ, as publisher |
| `alert` | none | RabbitMQ, as consumer; the mail server over SMTP |

`api` and `auth` each have their own database and never read the other's tables.

## Authentication

1. `auth` signs two JWTs on register, login and refresh: a short-lived access token and a refresh
   token. Both name their type, so a refresh token does not work as an access token.
2. `api` holds no signing key. For each protected request, and for each WebSocket connection, it
   calls `ValidateToken` on `auth` and gets the account back.
3. The first authenticated request of a user stores their id and name in the database of `api`, for
   the messages to refer to. The row is written again only when the name has changed.

The e-mail address is visible to its owner in `/users/me`. Everybody else sees the id and name.

## Sign-up

```
web ──▶ api ──▶ auth ──▶ exchange "events" ──▶ queue "alert.user_signup" ──▶ alert ──▶ mail server
                         key "user.signup"          │         ▲
                                                    │         └── failed: again after a delay
                                                    ▼
                                      queue "alert.user_signup.dead"
```

`auth` publishes `user.signup` after the account is stored. `alert` sends the welcome mail and
acknowledges the event. If sending fails, it rejects the event and the quorum queue delivers it
again, up to 5 times with a delay that grows from 1 to 30 seconds. After that, or right away when
the event cannot be understood, it goes to the dead-letter queue. The delayed retry needs
RabbitMQ 4.3 or later.

Addresses and names never reach the log of `alert`.

## When something is down

| Down | Effect |
|------|--------|
| `auth` | `api` answers 503 where it needs an account; `GET /api/messages` still works. It reconnects by itself. |
| RabbitMQ | Sign-up works, but its event is logged and dropped, so no welcome mail is sent. `auth` and `alert` reconnect by themselves. |
| Mail server | `alert` retries, then dead-letters. |
| `api` | `web` answers 503, or 504 when the API takes longer than 5 seconds. |

Publishing is best effort on purpose, so that the broker cannot block a registration. To guarantee
the event, store it in the transaction that creates the account (the outbox pattern).

## Real time

Clients connect to `/socket` of `api` with an access token. `messages:lobby` pushes every change to
a message, whether it came in over REST or over a channel, through Phoenix PubSub. `room:lobby` is a
plain chat room that stores nothing. The events are listed in the [API reference](API.md#websocket).
