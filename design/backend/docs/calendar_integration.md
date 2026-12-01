# Calendar — Frontend Integration Guide

Audience: the web client developer.

The backend implements the **My calendar** screen from
`designs/tms-app 11.html`. Endpoint contracts are in
[`calendar_docs.md`](calendar_docs.md). This guide maps the design's month/week
grid, day panel, booking dialog and meeting detail dialog to the live routes.

## Base URL and auth

- Base path: `/calendar`
- Every route needs `Authorization: Bearer <JWT>`.
- `{workspace_id}` is the workspace UUID.
- Trailing slashes are required.
- Feed/list/availability responses are plain arrays or objects. They are
  deliberately not paginated.

## Routes at a glance

| Route name | Method and path |
| --- | --- |
| `calendar:feed` | `GET /calendar/get-feed/{workspace_id}/?date_from=&date_to=` |
| `calendar:list-meetings` | `GET /calendar/list-meetings/{workspace_id}/?status=` |
| `calendar:get-meeting` | `GET /calendar/get-meeting/{meeting_id}/` |
| `calendar:create-meeting` | `POST /calendar/create-meeting/{workspace_id}/` |
| `calendar:respond-meeting` | `POST /calendar/respond-meeting/{meeting_id}/` |
| `calendar:resolve-proposal` | `POST /calendar/resolve-proposal/{meeting_id}/` |
| `calendar:cancel-meeting` | `POST /calendar/cancel-meeting/{meeting_id}/` |
| `calendar:get-availability` | `GET /calendar/get-availability/{workspace_id}/{user_id}/?date=&duration=` |

## Screen map

### Page header and grid

On mount:

1. Compute the visible range for the current month/week.
   Use `date_from` = first visible grid day and `date_to` = last visible grid
   day. The backend also accepts missing dates and defaults to today − 7
   through today + 35.
2. Call `GET get-feed` once.
3. Group items by `date` in the client. The backend returns UTC timestamps but
   the `date` field is already the **workspace-local** day.
4. Poll `get-feed` every 30 seconds while the page is open, matching the mock.

The backend caps a range at 62 days. A six-week grid fits comfortably; a
month view requesting a whole year will return
`422 "Pick a shorter range."`.

### Filters

The design's filter chips map directly to `kind`:

`task`, `review`, `birthday`, `milestone`, `project`, `routine`, `clock`,
`holiday`, `meeting`, `reminder`.

The client should filter locally after one feed call. The backend has no
`kind` query parameter; filtering client-side keeps counts instant and matches
the design.

### All-day rows

`start_at = null` means all-day. These sort after timed items on the same
day. Use `kind` for the label and icon, `status` for the chip and `done` for
the completed style.

### Day panel

Use `ref_id` for the “Open” action:

| Kind | Suggested action | Target |
| --- | --- | --- |
| `task` | Open / Review | `/tasks?task=<ref_id>` |
| `review` | Review | `/tasks?task=<ref_id>` |
| `birthday` | Wish them | Birthday card flow using `person.id` |
| `milestone` | View project | `/projects/<ref_id>` |
| `project` | View project | `/projects/<ref_id>` |
| `routine` | Log it / Logged | Routine log screen using `ref_id` and `date` |
| `clock` | Details | Attendance record/details view |
| `holiday` | No action | Show the holiday name |
| `meeting` | Details | Open the meeting dialog with `ref_id` |
| `reminder` | Open journal | `/journal` using note `ref_id` |

For `routine`, the occurrence date is `date` and the routine id is `ref_id`.
For a dismissed/fired reminder, `status` is `fired` or `done` and `done`
drives the completed state.

### “N meetings need your answer” banner

Call `GET list-meetings` after the feed and count meetings where:

```text
can_respond && my_response === "pending" && proposal === null
```

or:

```text
can_resolve_proposal
```

Use `meeting.title`, `organizer`, and `proposal.by`/`proposal.note` plus
`proposal.start_at` for the banner copy. The design's copy is:

- “{{count}} meeting needs your answer”
- “{{count}} meetings need your answer”
- “{{name}} suggested {{when}}”
- “From {{name}}”

The backend already excludes cancelled/ended meetings from the action flags,
so you do not need to re-check `end_at`.

### Meeting detail dialog

Open with `GET get-meeting/{meeting_id}`. Render:

- `status` badge: waiting for answers / confirmed / declined / cancelled.
- `organizer`, `attendees` with `response`.
- `link` as “Join the call”, `location` as “Where”.
- `proposal` as a card when present.
- `conversation_id` as “Open the chat” when set.

Drive buttons strictly from the flags:

| Flag | Action |
| --- | --- |
| `can_respond` | Accept / Decline / Suggest another time |
| `can_resolve_proposal` | Use this time / Keep the original |
| `can_cancel` | Cancel meeting |

Call the matching endpoint, replace the meeting with the response, invalidate
`get-feed` and `list-meetings`, and refresh the banner. The feed includes
meetings where the caller has not declined; after a decline, refetch the feed.

Suggested-time dialog sends:

```json
{
  "action": "propose",
  "start_at": "2026-11-29T14:00:00+01:00",
  "end_at": "2026-11-29T15:00:00+01:00",
  "note": "Later works"
}
```

Both times are required. The backend rejects a missing/invalid range with
`422 "Pick a new start and end time."` and a past start with
`422 "Pick a time that has not passed yet."`.

If the suggested time passes before the organiser answers, accepting it
returns `409 "That suggested time has passed."`; the organiser can still keep
the original time or decline from the banner.

### Book a meeting dialog

1. **Who** — use the people directory and exclude the current user. The client
   may allow multiple people; the backend accepts a list.
2. **When** — date picker and duration (15, 30, 45 or 60 minutes).
3. **Free times** — call `get-availability` for the **first selected person**
   with the chosen date and duration.
   - `work_start = null` → show “{{name}} isn't working this day.”
   - `slots = []` → show “No free times this day. Try another day.”
   - Render `busy` as a non-clickable background layer; `label` is only set
     when the organiser is also in that meeting.
4. **Own time** — allow “Set my own time” to skip slots. `create-meeting`
   still validates the final range.
5. **Details** — title is required (max 120). Link, location and note are
   optional. Send `link: ""` when the field is empty; the backend stores it as
   null.
6. **Send** — `POST create-meeting` returns the meeting. Show
   “Request sent to {{count}} people.”, then invalidate the feed and the
   meeting list.

When the dialog is opened from a chat, pass that chat's id as
`conversation_id`. The backend validates access, posts the meeting request as
an ordinary text message, and notifies chat members normally.

### Add reminder dialog

This is not a calendar write endpoint. The design's reminder is a Journal note:

- Create: `POST /note/create-note/{workspace_id}/` with `title`, `body`,
  `remind_at` and `alarm`.
- Schedule later: `PUT /note/set-reminder/{note_id}/`.
- Remove: `DELETE /note/clear-reminder/{note_id}/`.
- Dismiss a ringing reminder: `POST /note/dismiss-reminder/{note_id}/`.

After saving, refetch the feed. The reminder appears with `kind="reminder"`,
`status="scheduled"` / `"fired"` / `"done"`, and `done` is true only after it
is dismissed.

The “Mark as done” button should be shown for a firing reminder. A scheduled
reminder can be cleared with `clear-reminder`; the backend returns
`409 "That reminder is not ringing."` if `dismiss-reminder` is called too
early.

## Polling and refresh

The mock polls every 30 seconds. Recommended refresh points:

- initial page load;
- every 30 seconds while visible;
- after booking, responding, resolving or cancelling;
- when a `calendar_meeting` notification arrives.

There is no calendar-specific realtime event. The existing
`notification.created` socket event is the fast path; polling remains the
source of truth after reconnect.

## Notification deep links

`calendar_meeting` notifications carry `meeting_id` in both the HTTP
`NotificationRead` object and the `notification.created` realtime payload.
Clicking the notification should open:

```text
/calendar?meeting=<meeting_id>
```

Then call `get-meeting` with that id. If it returns `404`, show
“This meeting is no longer available.” and clear the query parameter.

## Error handling

| Status | Meaning |
| --- | --- |
| `403` | Not an active member, not allowed to answer/cancel, or not able to post in the chosen chat |
| `404` | Meeting not found or caller not in it; target person not in the workspace |
| `409` | The suggested time has already passed |
| `422` | Invalid range, missing attendee, past time, invalid link, bad propose times |

Show `detail` verbatim where possible. Pydantic validation errors may use
FastAPI's standard list body; read the first `msg` for a toast.
