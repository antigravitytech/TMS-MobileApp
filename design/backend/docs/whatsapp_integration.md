# WhatsApp Integration Guide (Frontend)

This summarizes what a frontend engineer needs to connect the web app to
the WhatsApp linking API. The full request/response reference is in
[`whatsapp_docs.md`](./whatsapp_docs.md).

## At a glance

- Base path: `/whatsapp`
- Auth: `Authorization: Bearer <access_token>` on every endpoint below
- Content type: `application/json`
- No push events: refetch `GET /whatsapp/get-link/` after any action
- One active WhatsApp number per user account

## The linking flow

Linking is confirmed in the web app, but the code is delivered in WhatsApp.
A user can start from either side.

**Chat-first (no web call needed before the code)**

1. User sends `LINK` to the business number on WhatsApp.
2. The bot replies with a 6-digit code, e.g. `Your linking code is 123456...`.
3. User opens the web app and enters the code.
4. Web app calls `POST /whatsapp/verify-link/` with the code.
5. On `200`, the number is linked; refresh `GET /whatsapp/get-link/`.

**Web-first (optional pre-step)**

1. User enters their number in the app.
2. Web app calls `POST /whatsapp/request-link/` with `{ "phone": "..." }`.
3. UI tells the user to send `LINK` on WhatsApp.
4. Continue from step 2 of the chat-first flow.

`request-link` never sends a message by itself. Do not show "code sent"
after calling it; show "send LINK on WhatsApp, then enter the code here".

## Suggested UI states

Drive the screen from `GET /whatsapp/get-link/`:

| Result | State | Show |
| --- | --- | --- |
| `null` | Not linked | Number input (optional), "Open WhatsApp and send LINK", code input |
| link with `status: "active"` | Linked | Number, `notifications_enabled` toggle, Unlink button |

There is no "pending" state returned by `get-link`, so keep pending UI in
local state after calling `request-link`.

## TypeScript shapes

```ts
type WhatsAppLink = {
  id: string;
  phone: string;
  status: "active";
  notifications_enabled: boolean;
  linked_at: string | null;
  expires_at: string | null;
};

type LinkRequest = {
  message: string;
  phone: string;
  expires_at: string;
};
```

```ts
// request-link
POST /whatsapp/request-link/  { phone: string }        -> LinkRequest

// verify-link
POST /whatsapp/verify-link/   { code: string }         -> WhatsAppLink

// get-link
GET  /whatsapp/get-link/                               -> WhatsAppLink | null

// update-preferences
PUT  /whatsapp/update-preferences/ { notifications_enabled: boolean }
                                                      -> WhatsAppLink

// unlink
DELETE /whatsapp/unlink/                               -> { message: string }
```

## Phone input

- Accept a local number, but send E.164: `+` and 8-15 digits.
- The backend normalises spaces, dots, dashes and parentheses; anything
  that does not become `+<digits>` returns `422`.
- Example: `+2348012345678`.

## Code input

- Six digits, but the API accepts 4-10 characters; validate as 6 digits in
  the UI.
- The code expires after `WHATSAPP_LINK_CODE_EXPIRE_MINUTES` (default 10).
- Five wrong attempts (`WHATSAPP_LINK_MAX_ATTEMPTS`) returns `429`; ask the
  user to send `LINK` again for a new code.
- `400` means wrong or expired. `404` means there is no pending code at
  all; prompt the user to send `LINK` on WhatsApp first.

## Error handling

| Status | Meaning | Suggested UI |
| --- | --- | --- |
| `401` | Token missing/expired | Send to login |
| `400` | Wrong or expired code | "That code is wrong or expired. Send LINK for a new one." |
| `404` | No pending link | "Send LINK on WhatsApp first." |
| `409` | User or number already linked | "This number is already linked to an account." |
| `422` | Bad phone or payload | Inline field error |
| `429` | Too many attempts | "Too many tries. Send LINK for a new code." |

`409` on `request-link` can also mean the current user already has a link;
refresh `get-link` before showing the error.

## Notification preferences

Two independent switches control WhatsApp alerts:

1. Per link: `PUT /whatsapp/update-preferences/` (`notifications_enabled`).
2. Per event: the `whatsapp` flag on
   `GET/PUT /notification/{get,update}-preferences/{workspace_id}/`.

A message is sent only when both are on. The event-level toggle exists next
to `in_app` and `email`; only show it when the user has an active link.

## Commands users can send in chat

Useful copy for the linking screen or a help panel:

- `LINK` - get a linking code
- `HELP` - full menu
- `STOP` / `UNSTOP` - pause or resume alerts
- `UNLINK` - disconnect the number (`UNLINK CONFIRM` to confirm)
- `TASKS` - your open tasks; `TASKS <status>` filters them by `TODO`,
  `DOING`, `REVIEW`, `RETURNED`, `DONE`, `CLOSED` or `ALL` (exact values such
  as `IN_PROGRESS` and `SUBMITTED` also work)
- `TASKS MORE` - the next page when a list has more than ten tasks
- `TODAY`, `CALENDAR`, `TOMORROW`, `BIRTHDAYS` - quick queries
- `CLOCKIN` / `CLOCKOUT` - record attendance
- `TASK TK-22`, `START TK-22`, `DONE TK-22`, `SUBMIT TK-22 <note>` - act on
  a task by its reference (the same `TK-22` shown in the web app). Case,
  spaces and the hyphen are optional: `tk22`, `TK 22` and `TK-22` all work.

`HELP` (and any unrecognised message) replies with a clickable menu, not
just text. WhatsApp caps a message at three reply buttons or ten list rows,
so the menu is split in two pages: the first covers the daily commands and a
`More commands` row opens the second page with task actions, linking and
alert controls. Row payloads use the same `menu:<command>` namespace as
typed commands, so taps and text route through one handler table.

The bot can only reply inside the 24-hour window opened by the user's last
message, which is why the user must message first.

## Things the frontend should not do

- Do not call `/whatsapp/webhook/`; Meta uses it.
- Do not assume `request-link` delivers an OTP; it only registers the number.
- Do not cache the link across sessions without refetching; unlinking and
  relinking on another device changes it.
