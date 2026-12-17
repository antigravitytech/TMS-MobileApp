# Voice API Documentation

Source: `tms/voice/routers.py`

**Prefix:** `/voice`

The mobile app records audio, transcribes it on device, and sends the
transcript here. The backend gives the transcript — plus the catalog in
`tms/voice/voice_destinations.json` (every page the app can open, its
actions and params), filtered to the caller's workspace kind, roles and
live pages — to the default OpenRouter model (`OPENROUTER_MODEL`). The
model picks one destination; the backend validates the answer against
the filtered catalog before returning it. The app looks the destination
key up in its own copy of the catalog and opens the route. Nothing is
executed server-side: actions with `requires_confirmation` are confirmed
in the app, and voice never deletes, pays, signs out or removes anyone.

## Resolve destination

`POST /voice/resolve-destination/{workspace_id}/` — name
`voice:resolve-destination`

Requires `Authorization: Bearer <JWT>` and an active membership of the
workspace in the path.

### Request

```json
{
  "transcript": "assign Tunde the sales report by Friday",
  "locale": "en",
  "timezone": "Africa/Lagos",
  "now": "2026-12-10T09:00:00+01:00",
  "roles": ["member"]
}
```

| Field | Required | Notes |
| --- | --- | --- |
| `transcript` | yes | What the user said (`text` is accepted as an alias). Blank → `422`. |
| `locale` | no | App language for `reply`/`clarify`, default `en`. |
| `timezone` | no | Device zone; defaults to the workspace's zone. |
| `now` | no | Device local time (ISO 8601) used for relative dates; defaults to server time. |
| `roles` | no | Supplemental catalog roles. The backend derives `member`/`admin`/`desk_staff` from the membership; `family_parent`/`family_child` can only come from the app. Unknown roles are dropped. |
| `live` | no | Default `true`. When true, non-live destinations and sections not live for this workspace kind are excluded. |

`workspace_kind` is derived server-side: the workspace `kind`, or its
`subtype` for `specials` workspaces (church, alumni, estate, event,
committee, club).

### Response

```json
{
  "destination": "new_task",
  "action": "prefill",
  "params": {
    "title": "Sales report",
    "assignee": "Tunde",
    "due": "2026-12-11"
  },
  "confidence": 0.9,
  "clarify": null,
  "reply": "Here's the task for Tunde, due Friday.",
  "matched": true
}
```

| Field | Notes |
| --- | --- |
| `destination` | A destination key from the catalog, or `null`. |
| `action` | An action key of that destination, or `null` to only open it. Global actions (`go_back`, `sign_out`) are returned with `destination: null`. |
| `params` | Values keyed by param name. Dates are `YYYY-MM-DD`, times `HH:mm`. Person/task/project/etc. values are names as the user said them (`"me"` for the speaker) — the app resolves them to IDs. Unknown keys and invalid enum values are dropped server-side. |
| `confidence` | `0`–`1`, clamped server-side. |
| `clarify` | A short question when the request is ambiguous or a required param is missing. |
| `reply` | One short sentence the app can show or speak, in the request locale. |
| `matched` | **Check this first.** `false` (with `destination: null`) when nothing fits — or when the AI is unavailable. Speak/show `clarify` (or `reply`) and let the user try again. |

### No-match example

```json
{
  "destination": null,
  "action": null,
  "params": {},
  "confidence": 0.3,
  "clarify": "Which project do you want to open?",
  "reply": "I didn't catch that. Could you say it another way?",
  "matched": false
}
```

### Failure behaviour

AI problems never surface as errors: a missing `OPENROUTER_API_KEY`, an
OpenRouter outage/timeout, malformed model output, or a destination
outside the filtered catalog all return `200` with `matched: false`.
Real errors are only auth/workspace ones: `401` unauthenticated, `403`
not an active member, `404` unknown workspace.
