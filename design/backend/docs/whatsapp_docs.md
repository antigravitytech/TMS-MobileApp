# WhatsApp API

Source: `tms/whatsapp/routers.py`, `tms/whatsapp/schemas.py`

Base path: `/whatsapp`. Every web-app endpoint below requires a Bearer
token (`Authorization: Bearer <access_token>`). Errors use the standard
`{"detail": "..."}` body.

| Method | Path | Route name | Purpose |
| --- | --- | --- | --- |
| `POST` | `/whatsapp/request-link/` | `whatsapp:request-link` | Register a number for linking |
| `POST` | `/whatsapp/verify-link/` | `whatsapp:verify-link` | Claim a number with the code from chat |
| `GET` | `/whatsapp/get-link/` | `whatsapp:get-link` | Current active link or `null` |
| `PUT` | `/whatsapp/update-preferences/` | `whatsapp:update-preferences` | Toggle WhatsApp alerts |
| `DELETE` | `/whatsapp/unlink/` | `whatsapp:unlink` | Deactivate the link |

The webhook routes (`GET`/`POST /whatsapp/webhook/`) are called by Meta, not
by the frontend. They are hidden from the OpenAPI schema.

## Link object

Most responses return the same shape:

| Field | Type | Notes |
| --- | --- | --- |
| `id` | UUID | Link id |
| `phone` | string | E.164 number, e.g. `+2348012345678` |
| `status` | string | `active` for the endpoints below |
| `notifications_enabled` | boolean | Whether WhatsApp alerts are on |
| `linked_at` | datetime or `null` | When the number was claimed |
| `expires_at` | datetime or `null` | Only set on the request-link response |

## `POST /whatsapp/request-link/`

Registers a phone number for linking, or reuses an existing pending link.
It does **not** send a message. The user must send `LINK` on WhatsApp; the
bot replies with a 6-digit code, which is then submitted to
`/whatsapp/verify-link/`.

Use it when the UI asks for a number before showing the code entry. The
`verify-link` flow also works without this call if the user already texted
`LINK` from the number.

**Request**

```json
{
  "phone": "+2348012345678"
}
```

`phone` is 8-20 characters, trimmed, and must normalise to E.164
(`+` followed by 8-15 digits), otherwise `422`.

**Response `200`**

```json
{
  "message": "Send LINK on WhatsApp to get your code, then enter it here.",
  "phone": "+2348012345678",
  "expires_at": "2026-12-07T09:15:00Z"
}
```

**Errors**

| Status | When |
| --- | --- |
| `401` | Missing or invalid token |
| `409` | The user already has an active link, or the number is linked to another account |
| `422` | Invalid phone format |

## `POST /whatsapp/verify-link/`

Claims the number that owns the code. The code was issued in the WhatsApp
chat by replying `LINK` (6 digits, valid for
`WHATSAPP_LINK_CODE_EXPIRE_MINUTES`, default 10). On success the link becomes
`active` and is attached to the current user.

The code is looked up by its hash, so the number does not need to be
registered from the web app first.

On success a WhatsApp message is sent to the number greeting the user by
name and telling them to reply `HELP` for the available commands.

**Request**

```json
{
  "code": "123456"
}
```

`code` is 4-10 characters.

**Response `200`**

```json
{
  "id": "0f4f8b5e-6a1f-4d5a-9f5e-2f4b8c1d7a90",
  "phone": "+2348012345678",
  "status": "active",
  "notifications_enabled": true,
  "linked_at": "2026-12-07T08:05:00Z",
  "expires_at": null
}
```

**Errors**

| Status | When |
| --- | --- |
| `400` | Code expired or wrong. A wrong code increments the attempt counter |
| `401` | Missing or invalid token |
| `404` | No pending code matches, and the user has no pending link |
| `409` | The user already has an active link, or the number is linked to another account |
| `429` | Too many wrong attempts (`WHATSAPP_LINK_MAX_ATTEMPTS`, default 5) |

## `GET /whatsapp/get-link/`

Returns the user's **active** link, or `null`. Pending links are not
returned, so `null` means "not linked" from the UI's point of view.

**Response `200`**

```json
{
  "id": "0f4f8b5e-6a1f-4d5a-9f5e-2f4b8c1d7a90",
  "phone": "+2348012345678",
  "status": "active",
  "notifications_enabled": true,
  "linked_at": "2026-12-07T08:05:00Z",
  "expires_at": null
}
```

or

```json
null
```

**Errors**

| Status | When |
| --- | --- |
| `401` | Missing or invalid token |

## `PUT /whatsapp/update-preferences/`

Turns WhatsApp alerts on or off for the active link.

**Request**

```json
{
  "notifications_enabled": false
}
```

**Response `200`**

```json
{
  "id": "0f4f8b5e-6a1f-4d5a-9f5e-2f4b8c1d7a90",
  "phone": "+2348012345678",
  "status": "active",
  "notifications_enabled": false,
  "linked_at": "2026-12-07T08:05:00Z",
  "expires_at": null
}
```

**Errors**

| Status | When |
| --- | --- |
| `401` | Missing or invalid token |
| `404` | No active link |
| `422` | Missing or non-boolean `notifications_enabled` |

## `DELETE /whatsapp/unlink/`

Deactivates the active link and clears its conversation sessions. The user
can link the number again later.

**Response `200`**

```json
{
  "message": "WhatsApp number unlinked."
}
```

**Errors**

| Status | When |
| --- | --- |
| `401` | Missing or invalid token |
| `404` | No active link |

## Related: notification preferences

WhatsApp delivery is also controlled per notification event. The
notification preference endpoints expose a `whatsapp` flag next to
`in_app` and `email`:

- `GET /notification/get-preferences/{workspace_id}/`
- `PUT /notification/update-preferences/{workspace_id}/`

A WhatsApp message is only sent when the event has `whatsapp: true`, the
user has an active link, and that link has `notifications_enabled: true`.

## Meta-facing webhook (not for the frontend)

### `GET /whatsapp/webhook/`

Meta's verification handshake. With `hub.mode=subscribe` and a matching
`hub.verify_token` it returns the raw `hub.challenge` (200). A wrong token is
403; an unconfigured token is 503.

### `POST /whatsapp/webhook/`

Receives signed events (`X-Hub-Signature-256`). Invalid signatures are 403,
oversized bodies 413 and malformed JSON 400. Valid events are stored
idempotently and acknowledged with:

```json
{
  "status": "ok"
}
```

Processing happens in Celery; Meta retries unacknowledged deliveries, so
duplicates are expected and ignored.
