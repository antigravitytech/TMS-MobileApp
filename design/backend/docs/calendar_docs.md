# Calendar API Documentation

Source: `tms/calendars/routers.py`

**Prefix:** `/calendar`

For the screen-by-screen client guide, see
[`calendar_integration.md`](calendar_integration.md).

The calendar is a personal view. Every endpoint is scoped to the signed-in
user; there is no admin view and no way to read someone else's feed. Meetings
are shared objects, but the feed and availability endpoints only expose what
belongs to the caller.

## Conventions

- Feed, meeting list, meeting creation and availability require an active
  membership of the workspace in the path.
- Single-meeting routes require the caller to be the organiser or an attendee;
  otherwise they return `404 "Meeting not found."`.
- Trailing slashes are required.
- Dates are `yyyy-MM-dd`. Timestamps are ISO 8601 with an offset (stored and
  returned in UTC).
- `date` values and the feed's day bucketing use the **workspace timezone**
  (`workspace.timezone`). Availability working hours and slots use the
  **attendance timezone** (`AttendanceSettings.timezone`, which is the
  workspace timezone unless an admin changed it). A timestamp belongs to the
  local day it falls on.
- People are returned as `UserBrief`:
  `{id, email, first_name, last_name, photo}`.
- Errors are `{ "detail": "Human sentence." }`.
- The feed, meeting list and availability endpoints return **plain arrays or
  objects**, not paginated envelopes.

## Enumerations

`CalendarKind`:

| Value | Label in the UI |
| --- | --- |
| `task` | Tasks |
| `review` | To review |
| `birthday` | Birthdays |
| `milestone` | Milestones |
| `project` | Project deadlines |
| `routine` | Reports & routines |
| `clock` | Clock-ins |
| `holiday` | Holidays |
| `meeting` | Meetings |
| `reminder` | Reminders |

`MeetingStatus` (computed, never stored):

| Value | Meaning |
| --- | --- |
| `pending` | At least one invitee has not answered |
| `confirmed` | Every invitee accepted |
| `declined` | Every invitee declined |
| `cancelled` | The organiser cancelled |

`MeetingResponse`: `pending`, `accepted`, `declined`.

## Calendar item object

```json
{
  "id": "task:1e9f8b6e-5a4a-4f9d-b1a2-3c4d5e6f7a8b",
  "kind": "task",
  "date": "2026-11-27",
  "start_at": null,
  "end_at": null,
  "title": "Payment webhook retry handler",
  "subtitle": "Checkout v2",
  "status": "in_progress",
  "color": "#6658c0",
  "ref_id": "1e9f8b6e-5a4a-4f9d-b1a2-3c4d5e6f7a8b",
  "person": {
    "id": "44444444-4444-4444-8444-444444444444",
    "email": "chioma@example.com",
    "first_name": "Chioma",
    "last_name": "Okafor",
    "photo": null
  },
  "done": false
}
```

`id` is stable and unique within the feed. `ref_id` is what the client opens:
task id, project id, routine id, meeting id, note id, user id, attendance
record id or holiday id.

## Feed rules

`GET /calendar/get-feed/{workspace_id}/` returns everything that has a date
for the caller. All items are filtered to the caller only.

| Kind | Source | Rule |
| --- | --- | --- |
| `task` | Tasks | Caller is the assignee, due date in range, not deleted. Completed tasks stay visible with `done=true`. |
| `review` | Tasks | Status is `submitted` and caller is the approver or alternate approver. |
| `project` | Projects | Caller owns, alternate-owns or is a project member; `target_date` is in range. |
| `milestone` | Milestones | Milestones of those projects, due date in range. |
| `birthday` | Members | Active members with a date of birth and `workspace` visibility; the `MM-DD` falls in range. The birth year is never returned. |
| `routine` | Routines | Active routines that apply to the caller by `all`, `team` or `person` scope; one item per due day. `done` is true when a log exists for that occurrence. |
| `clock` | Attendance records | The caller's records with `date` in range. |
| `holiday` | Attendance holidays | Observed holidays in range. |
| `meeting` | Meetings | Caller organises or attends, not cancelled, caller has not declined; local start day in range. |
| `reminder` | Journal notes | Caller's active notes with `remind_at` set and `reminder_state != none`; local day of `remind_at` in range. |

Stable id formats:

```text
task:<task_id>
review:<task_id>
project:<project_id>
milestone:<milestone_id>
birthday:<user_id>:<celebration_year>
routine:<routine_id>:<yyyy-MM-dd>
clock:<attendance_record_id>
holiday:<holiday_id>
meeting:<meeting_id>
reminder:<note_id>
```

Feed sorting is by `date`, then `start_at` with all-day items last.

### `GET /calendar/get-feed/{workspace_id}/`

**Query:**

| Param | Type | Default | Notes |
| --- | --- | --- | --- |
| `date_from` | date | today − 7 | Workspace-local date |
| `date_to` | date | today + 35 | Workspace-local date |

The range is inclusive. `date_to < date_from` returns
`422 "date_to must be on or after date_from."`. A span greater than 62 days
(`date_to - date_from > 62`) returns `422 "Pick a shorter range."`.

**Sample response:**

```json
[
  {
    "id": "meeting:88888888-8888-4888-8888-888888888888",
    "kind": "meeting",
    "date": "2026-11-27",
    "start_at": "2026-11-27T09:00:00Z",
    "end_at": "2026-11-27T09:30:00Z",
    "title": "Weekly check-in",
    "subtitle": "Tunde Bakare",
    "status": "confirmed",
    "color": null,
    "ref_id": "88888888-8888-4888-8888-888888888888",
    "person": {
      "id": "44444444-4444-4444-8444-444444444444",
      "email": "tunde@example.com",
      "first_name": "Tunde",
      "last_name": "Bakare",
      "photo": null
    },
    "done": false
  },
  {
    "id": "birthday:77777777-7777-4777-8777-777777777777:2026",
    "kind": "birthday",
    "date": "2026-11-27",
    "start_at": null,
    "end_at": null,
    "title": "Mia Bello",
    "subtitle": "Designer",
    "status": null,
    "color": null,
    "ref_id": "77777777-7777-4777-8777-777777777777",
    "person": {
      "id": "77777777-7777-4777-8777-777777777777",
      "email": "mia@example.com",
      "first_name": "Mia",
      "last_name": "Bello",
      "photo": null
    },
    "done": false
  }
]
```

---

## GET `/calendar/list-meetings/{workspace_id}/`

Returns every meeting the caller organises or is invited to, sorted by
`start_at` ascending. It is a **plain array**.

**Query:** `status` is optional and filters on the computed status:
`pending`, `confirmed`, `declined` or `cancelled`.

**Sample response:**

```json
[
  {
    "id": "88888888-8888-4888-8888-888888888888",
    "title": "Quarter plan review",
    "note": "Bring the numbers for your team.",
    "link": "https://meet.google.com/abc-defg-hij",
    "location": "Board room",
    "start_at": "2026-11-28T13:00:00Z",
    "end_at": "2026-11-28T14:00:00Z",
    "organizer": {
      "id": "11111111-1111-4111-8111-111111111111",
      "email": "chioma@example.com",
      "first_name": "Chioma",
      "last_name": "Okafor",
      "photo": null
    },
    "attendees": [
      {
        "user": {
          "id": "44444444-4444-4444-8444-444444444444",
          "email": "tunde@example.com",
          "first_name": "Tunde",
          "last_name": "Bakare",
          "photo": null
        },
        "response": "pending"
      }
    ],
    "status": "pending",
    "proposal": null,
    "conversation_id": null,
    "my_response": "pending",
    "is_organizer": false,
    "can_respond": true,
    "can_resolve_proposal": false,
    "can_cancel": false,
    "created_at": "2026-11-26T10:00:00Z"
  }
]
```

---

## GET `/calendar/get-meeting/{meeting_id}/`

Returns one meeting when the caller is its organiser or an attendee.
Otherwise it returns `404 "Meeting not found."`.

**Sample response:** the `MeetingRead` object above.

---

## POST `/calendar/create-meeting/{workspace_id}/`

Books a meeting and sends the request.

**Sample request:**

```json
{
  "title": "Quick catch-up",
  "start_at": "2026-11-28T10:00:00+01:00",
  "end_at": "2026-11-28T10:30:00+01:00",
  "attendee_ids": ["44444444-4444-4444-8444-444444444444"],
  "link": "https://meet.google.com/abc-defg-hij",
  "location": "Board room",
  "note": "What's blocking checkout?",
  "conversation_id": null
}
```

Rules:

- The caller is removed from `attendee_ids` and duplicates collapse.
- After that, at least one other person is required →
  `422 "Pick at least one other person."`.
- Every invitee must be an active member of the workspace →
  `403 "You can only book people in this workspace."`.
- A start time more than one minute in the past →
  `422 "Pick a time that has not passed yet."`.
- `link` may be `""` or omitted; empty means no link.
- If `conversation_id` is set, the chat must belong to this workspace and the
  caller must be able to post in it. The request is posted there as an
  ordinary text message. A chat that cannot take the message fails the request
  before the meeting or its notifications are written.

Each invitee receives a `calendar_meeting` notification. Returns `201` with
the meeting payload.

---

## POST `/calendar/respond-meeting/{meeting_id}/`

Only an attendee may answer, and only until the meeting ends.

**Accept or decline:**

```json
{"action": "accept"}
```

```json
{"action": "decline", "note": "I'm travelling that day."}
```

**Suggest another time:**

```json
{
  "action": "propose",
  "start_at": "2026-11-29T14:00:00+01:00",
  "end_at": "2026-11-29T15:00:00+01:00",
  "note": "Later works"
}
```

For `propose`, start and end are required and must be in the future →
`422 "Pick a new start and end time."` or
`422 "Pick a time that has not passed yet."`.

An invalid caller gets
`403 "Only people invited can answer, and only before it starts."`.
Returns the updated `MeetingRead`.

---

## POST `/calendar/resolve-proposal/{meeting_id}/`

Only the organiser may answer an open proposal.

```json
{"accept": true}
```

- `accept=true` moves the meeting to the proposed time. The proposer becomes
  `accepted`; everyone else goes back to `pending`. If the suggested time has
  already passed, it returns `409 "That suggested time has passed."` and the
  meeting stays where it is.
- `accept=false` keeps the original time and notifies the proposer.

An invalid caller gets
`403 "Only the organiser can answer a suggested time."`.
Returns the updated `MeetingRead`.

---

## POST `/calendar/cancel-meeting/{meeting_id}/`

Only the organiser may cancel. Sets the meeting status to `cancelled` and
notifies every attendee. An invalid caller gets
`403 "Only the organiser can cancel this meeting."`.

---

## GET `/calendar/get-availability/{workspace_id}/{user_id}/`

Returns someone's working hours, busy meetings and free slots for one day.

**Query:**

| Param | Type | Default | Notes |
| --- | --- | --- | --- |
| `date` | date | today | Attendance-local date |
| `duration` | int | 30 | Clamped to 15–240 minutes |

The caller and the target must be active workspace members. Otherwise:
`404 "That person is not in this workspace."`.

Working hours come from the attendance schedule. An off day or observed
holiday returns `work_start=null`, `work_end=null` and no slots.

Busy slots are the target's non-cancelled, non-declined meetings. `label` is
the meeting title **only when the caller is also in that meeting**; otherwise
it is `null`. Free slots:

- step every 30 minutes from the work start;
- must finish by the work end;
- must not be in the past;
- must not overlap the target's busy meetings;
- must not overlap the caller's own meetings.

**Sample response:**

```json
{
  "date": "2026-11-28",
  "user": {
    "id": "44444444-4444-4444-8444-444444444444",
    "email": "tunde@example.com",
    "first_name": "Tunde",
    "last_name": "Bakare",
    "photo": null
  },
  "work_start": "09:00",
  "work_end": "17:00",
  "busy": [
    {
      "start_at": "2026-11-28T09:00:00Z",
      "end_at": "2026-11-28T09:30:00Z",
      "label": null
    }
  ],
  "slots": [
    {
      "start_at": "2026-11-28T09:30:00Z",
      "end_at": "2026-11-28T10:00:00Z"
    }
  ]
}
```

Availability is intentionally based on the first selected person. Booking
several people at once does not yet intersect their free times.

---

## Notifications

Meeting lifecycle events create the notification kind `calendar_meeting`.
`NotificationRead` (and the realtime `notification.created` payload) includes
an optional `meeting_id`:

```json
{
  "kind": "calendar_meeting",
  "meeting_id": "88888888-8888-4888-8888-888888888888",
  "message": "Chioma Okafor wants to meet: \"Quick catch-up\", Sat 28 Nov, 10:00 am."
}
```

The web app opens `/calendar?meeting=<meeting_id>` on click. The actor is
never notified about their own action. `calendar_meeting` maps to the `other`
event, which is not part of the Settings notification matrix: it has no
preference row, so it is always in-app only and email is never sent for it.

## Reminders

Calendar reminders are **Journal notes**, not calendar rows. Create them with
`POST /note/create-note/{workspace_id}/` (`title`, `body`, `remind_at`,
`alarm`) or schedule an existing note with
`PUT /note/set-reminder/{note_id}/`. The feed reads them; this module has no
reminder write endpoint.

## Meeting access notes

- Meetings survive membership changes so the history remains available.
- A removed member keeps their meeting history and can still open a single
  meeting with `get-meeting`, but they can no longer call the workspace
  feed/list/create/availability routes and every write route
  (`respond-meeting`, `resolve-proposal`, `cancel-meeting`) returns
  `403 "Not a member of this workspace."`. Meetings they organised or attended
  remain visible to the other participants.
- Availability never exposes the title of a meeting the caller is not in.
- Birthdays never expose the year.
