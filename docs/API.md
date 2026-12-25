# API reference

| | Base URL | Interactive docs |
|---|---|---|
| API (Phoenix) | `http://localhost:4000/api` | http://localhost:4000/swaggerui |
| Gateway (Bun) | `http://localhost:3000/api` | http://localhost:3000/swagger |

The gateway passes the same paths on to the API and returns its status and body unchanged. Only two
request bodies differ: the gateway takes the fields of register and of a message without the outer
`user` or `message` object.

```bash
curl http://localhost:4000/api/messages -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"message": {"content": "Hello"}}'

curl http://localhost:3000/api/messages -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"content": "Hello"}'
```

## Endpoints

"Token" means that the request needs `Authorization: Bearer <access_token>`.

| Request | Token | Success |
|---------|-------|---------|
| `GET /health` | | 200, status of the API; the gateway has its own at `/health`, outside `/api` |
| `POST /auth/register` | | 201, [session](#session) |
| `POST /auth/login` | | 200, session |
| `POST /auth/refresh` | | 200, session |
| `GET /auth/validate` | yes | 200, `{"valid": true, "user": {...}}` |
| `GET /users/me` | yes | 200, the [account](#session) of the caller |
| `GET /users` | yes | 200, the first 100 users |
| `GET /users/:id` | yes | 200, one user |
| `GET /messages` | | 200, the latest 50 messages, the oldest of them first |
| `GET /messages/:id` | yes | 200, one message |
| `POST /messages` | yes | 201, the message |
| `PUT /messages/:id` | yes, author only | 200, the message |
| `DELETE /messages/:id` | yes, author only | 204 |

The API knows a user from their first authenticated request on, so `/users` does not list somebody
who has only registered.

### Request bodies

```jsonc
// POST /auth/register: password from 6 characters to 72 bytes, name is optional
{"user": {"email": "user@example.com", "password": "password123", "name": "John Doe"}}

// POST /auth/login
{"email": "user@example.com", "password": "password123"}

// POST /auth/refresh
{"refresh_token": "eyJ..."}

// POST /messages and PUT /messages/:id: 1 to 1000 characters
{"message": {"content": "Hello, world!"}}
```

### Session

```json
{
  "user": {
    "id": 1,
    "email": "user@example.com",
    "name": "John Doe",
    "created_at": "2026-01-01T00:00:00Z",
    "updated_at": "2026-01-01T00:00:00Z"
  },
  "access_token": "eyJ...",
  "refresh_token": "eyJ...",
  "expires_in": 3600
}
```

`expires_in` is the lifetime of the access token in seconds.

### Message

```json
{
  "message": {
    "id": 1,
    "content": "Hello, world!",
    "user": {"id": 1, "name": "John Doe"},
    "inserted_at": "2026-01-01T00:00:00Z",
    "updated_at": "2026-01-01T00:00:00Z"
  }
}
```

A list comes as `{"messages": [...]}`, users as `{"user": {...}}` and `{"users": [...]}`. The e-mail
address is only part of the caller's own account.

## Errors

| Status | Body | When |
|--------|------|------|
| 401 | `{"error": "unauthenticated"}` | The token is missing, expired or invalid |
| 401 | `{"error": "Invalid email or password"}` | Login refused |
| 403 | `{"error": "You can only update your own messages"}` | Not the author |
| 404 | `{"errors": {"detail": "Not Found"}}` | No such record or path |
| 422 | `{"errors": {"content": ["..."]}}` | A field of the request is invalid |
| 422 | `{"error": "..."}` | Register refused, for example because the address is taken |
| 503 | `{"error": "The auth service is unavailable"}` | The API cannot reach auth |

The gateway answers in its own format when it refuses a request itself: 422 for an invalid body or id,
404 for an unknown path.

## WebSocket

Connect to the API with an access token:

```
ws://localhost:4000/socket/websocket?vsn=2.0.0&token=<access_token>
```

With `vsn=2.0.0` every frame is an array: `[join_ref, ref, topic, event, payload]`. The `phoenix`
package on npm takes care of this.

### `messages:lobby`

| Direction | Event | Payload |
|-----------|-------|---------|
| receive | `messages_history` | `{"messages": [...]}`, the latest 50, after joining |
| send | `new_message` | `{"content": "Hello!"}`; the reply holds the message, or the errors |
| receive | `new_message`, `message_updated` | `{"message": {...}}` |
| receive | `message_deleted` | `{"message_id": 1}` |

The events also arrive for changes made over REST.

### `room:lobby`

| Direction | Event | Payload |
|-----------|-------|---------|
| send | `shout` | `{"message": "Hello!"}` |
| receive | `shout` | `{"user": {"id": 1, "name": "John Doe"}, "message": "Hello!", "timestamp": "..."}` |
| send | `ping` | `{}`; the reply is `{"pong": "<time>"}` |

Any other `room:<name>` works the same way. Nothing is stored.
