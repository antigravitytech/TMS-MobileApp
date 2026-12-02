# Realtime WebSocket Documentation

Source: `tms/realtime/routers.py`

**Prefix:** none

**Endpoint:** `GET /ws/` (WebSocket upgrade)

One authenticated socket per client carries chat, typing, notification and
presence events for the signed-in account. There is no separate socket per
conversation and nothing to subscribe to: every event the account is allowed
to see arrives on this connection.

For HTTP list/message endpoints see [chat_docs.md](chat_docs.md),
[notifications_docs.md](notifications_docs.md), [people_docs.md](people_docs.md),
[workspaces_docs.md](workspaces_docs.md), [teams_docs.md](teams_docs.md) and
[projects_docs.md](projects_docs.md).

---

## 1. Connecting

Browsers cannot set an `Authorization` header during a WebSocket handshake,
so the access JWT is passed in the query string:

```js
const socket = new WebSocket(
  `wss://api.example.com/ws/?token=${encodeURIComponent(accessToken)}`
);
```

Native and server clients may use a normal header instead:

```
Authorization: Bearer <JWT>
```

Rules:

- The token is the same access token used by HTTP endpoints.
- Expired tokens, non-access tokens, deleted users and tokens issued before a
  password change are rejected.
- The `Origin` header is checked against `CORS_ALLOW_ORIGINS` when present.
  Native clients that omit `Origin` are allowed.
- One account may hold up to `REALTIME_MAX_CONNECTIONS_PER_USER` sockets
  (default 5) so phone + desktop can stay connected. Exceeding the limit
  closes the newest socket with `4429`.

### Close codes

| Code | Meaning |
| --- | --- |
| `4401` | Missing, invalid or expired token |
| `4403` | Origin not allowed |
| `4429` | Too many sockets for the account |
| `1008` | Realtime disabled by configuration |
| `1009` | Client message exceeded `REALTIME_MAX_MESSAGE_BYTES` |
| `1011` | Internal failure |
| `1000` | Normal client disconnect |

Before closing `4401`/`4403`/`4429`, the server sends one `error` event so
the client can distinguish the reason from a network drop.

### First frame

After a successful handshake the server sends `connection.ready`:

```json
{
  "type": "connection.ready",
  "event_id": "6f0f2b3c9d6a4f87b7c1a8e0d5f4c2b1",
  "occurred_at": "2026-11-29T09:00:00+00:00",
  "data": {
    "user_id": "11111111-1111-4111-8111-111111111111",
    "connection_id": "b5a4c3d2e1f04a9b8c7d6e5f4a3b2c1d",
    "heartbeat_seconds": 25,
    "typing_ttl_seconds": 6
  }
}
```

Use this as the signal to start processing events, then fetch the current
list data (conversations, unread counters, notifications, member lists) once.
The socket only carries deltas after that point.

---

## 2. Event envelope

Every server event has the same envelope:

```json
{
  "type": "chat.message.created",
  "event_id": "6f0f2b3c9d6a4f87b7c1a8e0d5f4c2b1",
  "occurred_at": "2026-11-29T09:01:02.345678+00:00",
  "data": {}
}
```

- `event_id` is unique per event. Use it to drop duplicate deliveries.
- Delivery is best effort. Redis pub/sub does not replay events, so always
  resync through HTTP after reconnecting (see §7).
- `occurred_at` is UTC; timestamps inside `data` are ISO-8601 UTC strings.

---

## 3. Client → server messages

Send JSON text frames. Unknown types and malformed payloads produce an
`error` event but do not close the socket.

### `ping`

```json
{ "type": "ping" }
```

Response:

```json
{
  "type": "pong",
  "event_id": "...",
  "occurred_at": "...",
  "data": { "server_time": 1790000000.12 }
}
```

The server also refreshes presence heartbeats on its own; `ping` is only a
client-side liveness check.

### `typing.start`

```json
{ "type": "typing.start", "conversation_id": "34399df2-aa08-429c-a28a-0407a6d35362" }
```

- The caller must be able to read the conversation.
- Every other participant receives `chat.typing.started` (the typist's own
  devices do not).
- Send `typing.start` on the first keystroke and refresh it at most every
  3 seconds while the user keeps typing. Each frame extends the indicator
  and re-broadcasts `started` with a new `expires_at`.
- If no `typing.stop` arrives, the server expires the indicator after
  `REALTIME_TYPING_TTL_SECONDS` (6 seconds) and emits
  `chat.typing.stopped` automatically.

### `typing.stop`

```json
{ "type": "typing.stop", "conversation_id": "34399df2-aa08-429c-a28a-0407a6d35362" }
```

Send this when the input is cleared, the message is sent, or the composer
loses focus.

Errors (non-fatal):

```json
{
  "type": "error",
  "event_id": "...",
  "occurred_at": "...",
  "data": {
    "code": "typing_forbidden",
    "message": "You are not a participant of this conversation.",
    "request_type": "typing.start"
  }
}
```

Other error codes: `invalid_message`, `rate_limited`,
`message_too_big`.

---

## 4. Server → client event catalog

### Chat messages

| Event | Recipients | Data |
| --- | --- | --- |
| `chat.message.created` | All conversation participants (including the sender's other devices) | `conversation_id`, `workspace_id`, `message` |
| `chat.message.updated` | Participants | Same shape; edits and poll card changes |
| `chat.message.deleted` | Participants | `conversation_id`, `workspace_id`, `message_id`, `thread_root_id`, `deleted_at` |
| `chat.reaction.updated` | Participants | `conversation_id`, `workspace_id`, `message` |
| `chat.message.pinned` | Participants | `conversation_id`, `workspace_id`, `message` |
| `chat.typing.started` | Participants except the typist | `conversation_id`, `user`, `expires_at` |
| `chat.typing.stopped` | Participants except the typist | `conversation_id`, `user` |
| `chat.read.updated` | Participants (including the reader's devices) | `conversation_id`, `workspace_id`, `user_id`, `last_read_at`, `last_read_message_id` |
| `chat.state.updated` | The account's own devices | `conversation_id`, `is_muted`, `mentions_only`, `is_pinned`, `is_hidden` |

`message` is a `ChatMessageRead` (same schema as
`GET /chat/list-messages/`). It is serialized once for all recipients, so
these fields are deliberately neutral:

- `seen_by` is always `[]` and `seen_by_count` is `0`; use
  `chat.read.updated` for read receipts.
- `reactions[].reacted_by_me` is always `false`; derive it from
  `reactions[].users`.
- `poll.my_votes` is always `[]`; refetch the poll card after a vote event if
  the local user's selection matters.

The sender receives their own `chat.message.created` event on every device.
Avoid duplicating the message when the HTTP `POST /chat/send-message/`
response has already been inserted: dedupe by `message.id`.

Example:

```json
{
  "type": "chat.message.created",
  "event_id": "f1c2...",
  "occurred_at": "2026-11-29T09:01:02.345678+00:00",
  "data": {
    "conversation_id": "34399df2-aa08-429c-a28a-0407a6d35362",
    "workspace_id": "8a1f...",
    "message": {
      "id": "d4e5...",
      "conversation_id": "34399df2-aa08-429c-a28a-0407a6d35362",
      "type": "text",
      "body": "Hello",
      "sender": {
        "id": "11111111-1111-4111-8111-111111111111",
        "email": "ada@example.com",
        "first_name": "Ada",
        "last_name": "Lovelace",
        "photo": null,
        "job_title": null,
        "presence": null,
        "presence_custom": null,
        "presence_until": null
      },
      "attachments": [],
      "mentioned_users": [],
      "linked_task_ids": [],
      "reply_to": null,
      "thread": null,
      "reactions": [],
      "is_pinned": false,
      "edited_at": null,
      "seen_by": [],
      "seen_by_count": 0,
      "created_at": "2026-11-29T09:01:02.345678+00:00",
      "updated_at": "2026-11-29T09:01:02.345678+00:00"
    }
  }
}
```

### Chat lifecycle

| Event | Recipients | Data |
| --- | --- | --- |
| `chat.conversation.created` | Participants | Minimal conversation (see below) |
| `chat.conversation.updated` | Participants | Minimal conversation |
| `chat.conversation.deleted` | The account's own devices | `conversation_id`, `workspace_id`, `deleted_at` |
| `chat.conversation.members_changed` | Remaining participants + removed members | Minimal conversation plus `added_ids`, `removed_ids` |
| `chat.request.updated` | Participants | Minimal conversation with `request_status`, `responded_at` |

Minimal conversation:

```json
{
  "id": "34399df2-aa08-429c-a28a-0407a6d35362",
  "workspace_id": "8a1f...",
  "kind": "dm",
  "title": null,
  "is_private": false,
  "is_external": false,
  "group_id": null,
  "task_id": null,
  "request_status": "none",
  "requested_by_id": null,
  "responded_at": null,
  "last_message_at": "2026-11-29T09:01:02.345678+00:00",
  "updated_at": "2026-11-29T09:01:02.345678+00:00"
}
```

Fetch `GET /chat/get-conversation/{id}/` if the full detail (members, state,
peer) is needed.

### Notifications

| Event | Recipients | Data |
| --- | --- | --- |
| `notification.created` | The recipient's devices | `notification` |
| `notification.read` | All of the recipient's devices | `notification_id`, `workspace_id`, `read_at` |
| `notification.all_read` | All of the recipient's devices | `workspace_id`, `read_at` |

Notification payload:

```json
{
  "id": "c1a2...",
  "workspace_id": "8a1f...",
  "kind": "chat_message",
  "category": "chat",
  "message": "Ada mentioned you in #general",
  "actor": {
    "id": "11111111-1111-4111-8111-111111111111",
    "email": "ada@example.com",
    "first_name": "Ada",
    "last_name": "Lovelace",
    "photo": null
  },
  "task_id": null,
  "conversation_id": "34399df2-aa08-429c-a28a-0407a6d35362",
  "conversation_kind": "channel",
  "conversation_title": "General",
  "meeting_id": null,
  "is_read": false,
  "created_at": "2026-11-29T09:01:02.345678+00:00"
}
```

This is a compact version of `NotificationRead`. Increment the unread badge
locally; refetch `GET /notification/list-notifications/` for the full row if
needed. Notifications created by Celery jobs (reminders, birthdays, digests,
visitor alerts) arrive through the same event because Celery publishes to the
same Redis channel.

A chat message can produce both `chat.message.created` and
`notification.created`. Only show one toast: prefer the notification for
background chats and suppress it while that conversation is open.

### Presence

| Event | Recipients | Data |
| --- | --- | --- |
| `presence.updated` | Workspace peers + people sharing a chat | `user_id`, `workspace_id`, `presence`, `custom`, `until`, `changed_by` |

```json
{
  "type": "presence.updated",
  "event_id": "ab12...",
  "occurred_at": "2026-11-29T09:05:00+00:00",
  "data": {
    "user_id": "22222222-2222-4222-8222-222222222222",
    "workspace_id": "8a1f-...",
    "presence": "available",
    "custom": null,
    "until": null,
    "changed_by": "connection"
  }
}
```

`changed_by` is `connection`, `manual` or `reconciler`.

---

## 5. Presence semantics

Presence is stored in the existing `user_presence` table (one row per
workspace) and exposed by the people/member/chat list endpoints.

| Stored value | Meaning |
| --- | --- |
| `offline` | No live socket for the account |
| `available` | Socket connected, no manual status |
| `busy` | Socket connected, manual status |
| `meeting` | Socket connected, manual status |
| `away` | Socket connected, manual status |
| `dnd` | Socket connected, manual status |
| `leave` | Socket connected, manual status |

Lifecycle rules:

- A user with no presence row is **offline**.
- Connecting a socket sets every workspace row to `available` and clears
  `presence_custom`/`presence_until`.
- A second device connecting also resets to `available` (manual status is
  intentionally not preserved across socket changes).
- Closing the **last** socket sets every row to `offline` and clears the
  manual text/timer.
- A timed manual status (`until`) that expires while connected falls back to
  `available` on read.
- If a process crashes, the Redis heartbeat expires after
  `REALTIME_ONLINE_TTL_SECONDS`; the `reconcile-realtime-presence` Celery job
  then marks the row `offline` and emits `presence.updated`.
- `presence == "offline"` means offline; every other value means online with
  an optional manual label.

Manual status remains available through
`PUT /people/set-status/{workspace_id}/` for `busy`, `meeting`, `away`,
`dnd` and `leave`. The socket lifecycle owns `available`/`offline`; the manual
endpoint rejects those two values with `422`.

### List endpoint fields

The following responses include `presence`, `presence_custom` and
`presence_until`:

- `GET /workspace/list-members/{workspace_id}/`
- `GET /people/list-people/{workspace_id}/`
- `GET /people/list-statuses/{workspace_id}/`
- `GET /people/get-person/{workspace_id}/{user_id}/`
- `GET /team/list-members/{team_id}/` and `GET /team/get-team/{team_id}/`
- `GET /project/list-members/{project_id}/` and
  `GET /project/get-project/{project_id}/`
- `GET /chat/search-people/{workspace_id}/`
- `GET /chat/get-conversation/{conversation_id}/` (members)
- `GET /chat/list-conversations/{workspace_id}/` (peer/member previews)

`ChatPersonRead` uses `presence: null` when presence was not loaded (message
senders, reactions). Treat `null` as "unknown", not offline.

Fetch the relevant list once on login/online, then apply `presence.updated`
events. A reconnect should refetch because events missed while offline are
not replayed.

---

### Other domains

Task assignments, approvals, comments, routines, attendance limits, visitor
arrivals and similar features already create notifications. They arrive as
`notification.created`; no separate domain event is emitted. Chat is the only
domain with granular message/conversation events.

---

## 6. Reacting to events

Recommended client flow:

1. On `connection.ready`: fetch conversations, unread counters, notifications
   and member lists.
2. `chat.message.created` → insert by `message.id` (dedupe), bump unread only
   if the conversation is not open and the sender is not the current user.
3. `chat.message.updated` → replace the message by id.
4. `chat.message.deleted` → remove the message and its thread replies.
5. `chat.reaction.updated` / `chat.message.pinned` → replace the message.
6. `chat.read.updated` → update read receipts and clear the unread badge when
   the reader is the current user.
7. `notification.created` → increment the bell badge, prepend the
   notification. `notification.read`/`notification.all_read` → decrement or
   clear.
8. `presence.updated` → update any rendered member row for `user_id`.
9. `chat.typing.started` → show the indicator until `expires_at`.
   `chat.typing.stopped` → hide it.
10. `chat.conversation.*` / `chat.request.updated` → refetch the conversation
    list and the affected detail.

---

## 7. Reconnect and resync

Events are not persisted. On disconnect:

1. Reconnect with exponential backoff (1s, 2s, 4s, … capped at 30s) and a
   fresh access token.
2. After `connection.ready`, refetch:
   - `GET /chat/list-conversations/{workspace_id}/` (unread counts);
   - the open conversation's latest page of messages;
   - `GET /notification/list-notifications/{workspace_id}/?unread_only=true`;
   - visible member/people lists.
3. Drop locally queued events older than the refetch result to avoid
   double-applying deltas.

Close code `4401` means the token expired or the password changed: refresh
the login session instead of retrying with the same token.

---

## 8. Configuration

| Variable | Default | Purpose |
| --- | --- | --- |
| `REALTIME_ENABLED` | `true` | Master switch; disables the socket endpoint |
| `REALTIME_CHANNEL` | `tms:realtime` | Redis pub/sub channel prefix |
| `REALTIME_HEARTBEAT_SECONDS` | `25` | How often each socket refreshes its Redis heartbeat |
| `REALTIME_ONLINE_TTL_SECONDS` | `75` | Heartbeat validity window |
| `REALTIME_TYPING_TTL_SECONDS` | `6` | Typing indicator auto-expiry |
| `REALTIME_MAX_CONNECTIONS_PER_USER` | `5` | Device limit per account (`0` = unlimited) |
| `REALTIME_MAX_MESSAGE_BYTES` | `8192` | Max client frame size |
| `REALTIME_ORIGIN_CHECK` | `true` | Validate browser `Origin` |
| `REALTIME_RECONCILE_BATCH_SIZE` | `1000` | Max presence rows per reconcile run |

The Redis channel is scoped by `ENVIRONMENT`, so two deployments sharing a
Redis instance do not exchange events.

---

## 9. Deployment and scaling

- Run Redis in production. The app publishes events to the
  `REALTIME_CHANNEL:<ENVIRONMENT>` channel and every gunicorn worker
  subscribes. Without Redis, only the worker that handled the HTTP request
  delivers to its own sockets.
- No sticky sessions are required: any worker can receive any event through
  Redis.
- Traefik and the existing single `app` port forward WebSocket upgrades
  automatically; no compose change is required.
- Socket connections are long-lived. Terminate/restart workers gracefully
  where possible: clients reconnect and resync.
- Celery workers only publish; they do not accept sockets. Notifications
  created by Celery jobs therefore reach connected clients.

---

## 10. Security notes

- Prefer `wss://` in production so the token and message bodies are encrypted.
- Query-string tokens can appear in access logs. The app's request logger
  logs only the path, not the query string, but reverse proxies should also
  be checked. Native clients should use the `Authorization` header.
- A socket can only read conversations its account can access. Typing events
  re-check conversation access on every start.
- The origin check prevents a malicious site from opening a socket with a
  stolen browser token.
- Client frames are size-limited, rate-limited (120 per minute per socket)
  and schema-validated. The server never accepts an arbitrary
  "publish/subscribe" frame.

---

## 11. Quick test

```bash
docker compose run --rm app sh -c \
  'python -m pytest tests/test_realtime.py -v -s -p no:warnings'
```

For manual testing:

```js
const ws = new WebSocket(`ws://localhost:8081/ws/?token=${token}`);
ws.onmessage = (event) => console.log(JSON.parse(event.data));
ws.onopen = () => {
  ws.send(JSON.stringify({ type: "ping" }));
  ws.send(JSON.stringify({
    type: "typing.start",
    conversation_id: "34399df2-aa08-429c-a28a-0407a6d35362",
  }));
};
```
