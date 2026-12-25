#!/usr/bin/env bash
# Follows one sign-up through a running stack, development or production:
# web -> api -> auth -> RabbitMQ -> alert -> Mailpit.
set -euo pipefail

web=${WEB_URL:-http://localhost:3000}
mailpit=${MAILPIT_URL:-http://localhost:8025}
email="smoke-$(date +%s)-$RANDOM@example.com"

# request <expected status> <path> [curl options]: prints the response body
request() {
  local expected=$1 path=$2 response status
  shift 2
  response=$(curl -sS --max-time 10 -H "content-type: application/json" -w '\n%{http_code}' "$@" "$web$path")
  status=${response##*$'\n'}
  if [ "$status" != "$expected" ]; then
    echo "FAILED $path: expected $expected, got $status" >&2
    echo "${response%$'\n'*}" >&2
    return 1
  fi
  echo "${response%$'\n'*}"
}

account="{\"email\": \"$email\", \"password\": \"password123\", \"name\": \"Smoke Test\"}"
request 201 /api/auth/register -d "$account" >/dev/null
request 422 /api/auth/register -d "$account" >/dev/null
echo "ok  registered $email, once"

request 401 /api/auth/login -d "{\"email\": \"$email\", \"password\": \"wrong\"}" >/dev/null
token=$(request 200 /api/auth/login -d "{\"email\": \"$email\", \"password\": \"password123\"}" | jq -er .access_token)
request 200 /api/users/me -H "authorization: Bearer $token" | jq -e --arg email "$email" '.user.email == $email' >/dev/null
echo "ok  logged in"

request 401 /api/messages -d '{"content": "Nobody"}' >/dev/null
id=$(request 201 /api/messages -H "authorization: Bearer $token" -d "{\"content\": \"Hello from $email\"}" | jq -e .message.id)
request 200 /api/messages | jq -e --argjson id "$id" 'any(.messages[]; .id == $id)' >/dev/null
request 204 "/api/messages/$id" -X DELETE -H "authorization: Bearer $token" >/dev/null
echo "ok  posted, read and deleted a message"

for _ in $(seq 30); do
  mails=$(curl -sS --max-time 10 --get --data-urlencode "query=to:$email" "$mailpit/api/v1/search" | jq -e .messages_count)
  if [ "$mails" = 1 ]; then
    echo "ok  the welcome mail arrived"
    exit 0
  fi
  sleep 1
done
echo "FAILED: expected one welcome mail within 30 seconds, found $mails" >&2
exit 1
