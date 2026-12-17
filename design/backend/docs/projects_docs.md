# Project API Documentation

Source: `tms/projects/routers.py`

Project plan, template and leave endpoints are documented separately in
[project_plans_docs.md](project_plans_docs.md).

**Prefix:** `/project`

All endpoints require `Authorization: Bearer <JWT>`. Bodies are JSON.

## Enums

| Enum | Values |
| --- | --- |
| `health` | `on_track`, `at_risk`, `off_track` |
| `visibility` | `public`, `confidential` |
| `approval_policy` | `pm`, `pm_alt`, `any` |
| `project role` | `project_manager`, `sponsor`, `reviewer`, `team_lead`, `finance`, `member`, `viewer` |

## Access

Every person on a project has one project role. The project owner is always a
`project_manager`; anyone may hold several project-manager roles. Workspace
owners and admins can do everything a project manager can.

| Capability | Project manager, owner, workspace owner/admin | Sponsor | Finance | Team lead | Reviewer, member, viewer |
| --- | --- | --- | --- | --- | --- |
| `can_manage`, `can_invite` | Yes | | | | |
| `can_lead` | Yes | | | Yes | |
| `can_decide` | Yes | Yes | | | |
| `can_see_money` | Yes | Yes | Yes | | |
| `can_edit_money` | Yes | | Yes | | |

- Every endpoint requires an **active workspace membership** (invited guests
  join as active members with `is_guest: true` when they accept an invitation).
- A **guest** sees only the projects they are on, even public ones, and only
  the people on those projects.
- Non-guests see public projects. Confidential projects are hidden and return
  `403` unless they are a project member or a workspace manager.
- `title` is free text ("Site engineer") and never changes what someone can do.
- Project member lists, counts and previews only include people whose workspace
  membership is still `active`; deactivated people drop out automatically.
- A project can belong to a team in the same workspace, or to no team.
- The project owner must be an active workspace member.
- Removing a workspace member who owns a project is blocked with `409`;
  reassign the project first. Removing an alternate owner clears the
  reference automatically.

## Roles in a response

`list-projects` items and `get-project` include, for the person asking:

```json
"my_role": "team_lead",
"permissions": {
  "can_manage": false, "can_invite": false, "can_lead": true,
  "can_decide": false, "can_see_money": false, "can_edit_money": false
}
```

`my_role` is `null` when the person is not on the project (workspace managers
still get their full permissions). The web app switches to the full project
flow as soon as `permissions` is present in the response.

## Pagination

List endpoints return:

```json
{
  "items": [],
  "total": 0,
  "page": 1,
  "page_size": 20,
  "total_pages": 0
}
```

## Task-derived figures

Project, milestone and member task figures are computed from non-deleted
tasks. Definitions:

- `stats.total_tasks` — active project tasks (`closed` excluded).
- `stats.open_tasks` — tasks whose status is not `completed` or `closed`.
- `stats.submitted_tasks` — tasks currently `submitted`.
- `stats.returned_tasks` — tasks currently `returned`.
- `stats.completed_tasks` — tasks `completed`.
- `stats.overdue_tasks` — non-completed, non-closed tasks whose due date is
  before today.
- `stats.progress` — completed / active total × 100.
- `stats.on_time_rate` — completed on or before the due date / completed × 100.
- `stats.first_time_right_rate` — completed with zero returns / completed × 100.
- `members[].assigned_tasks` — active project tasks assigned to the member.
- `members[].completed_tasks` — completed project tasks assigned to the member.
- `members[].on_time_rate` — on-time completed tasks / completed × 100.
- `milestones[].task_count` — active tasks assigned to the milestone.
- `milestones[].completed_tasks` — completed milestone tasks.
- `milestones[].progress` — completed / active task_count × 100.

Closed tasks stay visible in task lists with `status=closed` but are excluded
from workload, overdue and progress figures.

`workspace_role` on a project member is the user's workspace role
(`owner`, `admin` or `member`).

`next_milestone` is real and is computed as the earliest milestone whose
`due_date >= today`.

---

## GET `/project/list-projects/{workspace_id}/`

- **Auth:** Active workspace member; confidential projects are filtered.
- **Query:**
  - `health` — `on_track | at_risk | off_track`
  - `team_id` — UUID
  - `owner_id` — UUID
  - `visibility` — `public | confidential`
  - `search` — name/description
  - `mine=true` — only projects the caller owns, alternates or belongs to
  - `page` (default 1), `page_size` (default 20, max 100)

### Sample Response Item

```json
{
  "id": "11111111-1111-4111-8111-111111111111",
  "workspace_id": "22222222-2222-4222-8222-222222222222",
  "team": {
    "id": "33333333-3333-4333-8333-333333333333",
    "name": "Tech Team",
    "color": "#6658c0"
  },
  "name": "Customer Portal Revamp",
  "slug": "customer-portal-revamp",
  "description": "Rebuild the customer portal",
  "color": "#6658c0",
  "owner": {
    "id": "44444444-4444-4444-8444-444444444444",
    "email": "chioma@example.com",
    "first_name": "Chioma",
    "last_name": "Okafor",
    "photo": null
  },
  "alternate_owner": null,
  "approval_policy": "pm_alt",
  "health": "on_track",
  "visibility": "public",
  "start_date": "2026-10-21",
  "target_date": "2026-11-20",
  "member_count": 3,
  "member_preview": [],
  "next_milestone": {
    "id": "55555555-5555-4555-8555-555555555555",
    "name": "Discovery",
    "due_date": "2026-10-28"
  },
  "stats": {
    "total_tasks": 0,
    "open_tasks": 0,
    "submitted_tasks": 0,
    "returned_tasks": 0,
    "completed_tasks": 0,
    "overdue_tasks": 0,
    "progress": 0.0,
    "on_time_rate": 0.0,
    "first_time_right_rate": 0.0
  },
  "my_role": "project_manager",
  "permissions": {
    "can_manage": true, "can_invite": true, "can_lead": true,
    "can_decide": true, "can_see_money": true, "can_edit_money": true
  },
  "created_at": "2026-10-21T10:00:00Z",
  "updated_at": "2026-10-21T10:00:00Z"
}
```

---

## POST `/project/create-project/{workspace_id}/`

- **Status Code:** `201 Created`
- **Auth:** Any active workspace member; the creator becomes PM by default.
- **Description:** Create a project and its owner/alternate/member
  memberships.

### Sample Payload

```json
{
  "name": "Customer Portal Revamp",
  "description": "Rebuild the customer portal",
  "team_id": "33333333-3333-4333-8333-333333333333",
  "owner_id": "44444444-4444-4444-8444-444444444444",
  "alternate_owner_id": "55555555-5555-4555-8555-555555555555",
  "member_ids": [
    "66666666-6666-4666-8666-666666666666"
  ],
  "members": [
    {"user_id": "66666666-6666-4666-8666-666666666666", "role": "team_lead", "title": "Site engineer"}
  ],
  "invites": [
    {"email": "sam@client.com", "role": "reviewer"}
  ],
  "health": "on_track",
  "visibility": "public",
  "approval_policy": "pm_alt",
  "color": "#6658c0",
  "start_date": "2026-10-21",
  "target_date": "2026-11-20",
  "invite_emails": ["newcollaborator@example.com"],
  "file_ids": ["aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"]
}
```

`file_ids` claims pictures pasted into `description` (ids from
`POST /file/upload/{workspace_id}/`).

All fields except `name` are optional. Server defaults:

| Field | Default |
| --- | --- |
| `owner_id` | current user |
| `health` | `on_track` |
| `visibility` | `public` |
| `approval_policy` | `pm_alt` |
| `start_date` | today |
| `target_date` | `start_date + 30 days` |
| `color` | `#6658c0` |

- `owner_id` and `alternate_owner_id` must be active workspace members and
  must differ.
- `team_id` must belong to the same workspace.
- `target_date` cannot be before `start_date`.
- The owner and alternate owner are automatically added as project members
  with the `project_manager` role.
- `members[]` sets a role and title per person and wins over `member_ids`.
  Everyone put on the project this way (not the creator) gets a
  `project_added` notification: "{first name} added you to the project
  '{project}'."
- `invites[]` sends project invitations by email; one that cannot be sent does
  not stop the rest.
- `invite_emails` optionally sends workspace/project invites to people who
  are not yet members. Each accepted invite also creates the project
  membership. Invites are only sent when the caller can invite members.
- No milestones are created automatically.

### Sample Response

Returns the project detail shape described in
`GET /project/get-project/{project_id}/`.

---

## GET `/project/get-project/{project_id}/`

- **Auth:** Project access rules.
- **Description:** Return the project with its members and milestones.

### Sample Response

```json
{
  "id": "11111111-1111-4111-8111-111111111111",
  "workspace_id": "22222222-2222-4222-8222-222222222222",
  "team": null,
  "name": "Customer Portal Revamp",
  "slug": "customer-portal-revamp",
  "description": "Rebuild the customer portal",
  "color": "#6658c0",
  "owner": {
    "id": "44444444-4444-4444-8444-444444444444",
    "email": "chioma@example.com",
    "first_name": "Chioma",
    "last_name": "Okafor",
    "photo": null
  },
  "alternate_owner": null,
  "approval_policy": "pm_alt",
  "health": "on_track",
  "visibility": "public",
  "start_date": "2026-10-21",
  "target_date": "2026-11-20",
  "member_count": 2,
  "member_preview": [],
  "next_milestone": null,
  "stats": {
    "total_tasks": 0,
    "open_tasks": 0,
    "submitted_tasks": 0,
    "returned_tasks": 0,
    "completed_tasks": 0,
    "overdue_tasks": 0,
    "progress": 0.0,
    "on_time_rate": 0.0,
    "first_time_right_rate": 0.0
  },
  "my_role": "project_manager",
  "permissions": {
    "can_manage": true, "can_invite": true, "can_lead": true,
    "can_decide": true, "can_see_money": true, "can_edit_money": true
  },
  "invites": [
    {
      "id": "99999999-9999-4999-8999-999999999999",
      "email": "sam@client.com",
      "role": "reviewer",
      "invited_by_name": "Chioma Okafor",
      "expires_at": "2026-12-11T09:00:00Z"
    }
  ],
  "members": [
    {
      "id": "77777777-7777-4777-8777-777777777777",
      "project_id": "11111111-1111-4111-8111-111111111111",
      "user": {
        "id": "44444444-4444-4444-8444-444444444444",
        "email": "chioma@example.com",
        "first_name": "Chioma",
        "last_name": "Okafor",
        "photo": null
      },
      "workspace_role": "owner",
      "role": "project_manager",
      "title": null,
      "is_guest": false,
      "assigned_tasks": 0,
      "completed_tasks": 0,
      "on_time_rate": 0.0,
      "created_at": "2026-10-21T10:00:00Z",
      "updated_at": "2026-10-21T10:00:00Z"
    }
  ],
  "milestones": [
    {
      "id": "55555555-5555-4555-8555-555555555555",
      "created_at": "2026-10-21T10:00:00Z",
      "updated_at": "2026-10-21T10:00:00Z",
      "name": "Discovery",
      "due_date": "2026-10-28",
      "position": 0,
      "task_count": 0,
      "completed_tasks": 0,
      "progress": 0.0
    }
  ],
  "created_at": "2026-10-21T10:00:00Z",
  "updated_at": "2026-10-21T10:00:00Z"
}
```

---

## PUT `/project/update-project/{project_id}/`

- **Auth:** Workspace owner/admin, project PM or alternate PM.
- **Description:** Partial update of project details.

### Sample Payload

```json
{
  "name": "Customer Portal v2",
  "description": null,
  "team_id": null,
  "owner_id": "44444444-4444-4444-8444-444444444444",
  "alternate_owner_id": null,
  "health": "at_risk",
  "visibility": "confidential",
  "approval_policy": "pm",
  "color": "#445566",
  "start_date": "2026-10-25",
  "target_date": "2026-12-01",
  "file_ids": ["aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"]
}
```

`file_ids` claims pictures pasted into `description`.

- Omitted fields are unchanged.
- `"team_id": null` detaches the project from its team.
- `"alternate_owner_id": null` clears the alternate PM.
- `"description": null` clears the description.
- New owners/alternates are automatically added as members.
- `target_date` cannot be before `start_date`.

Returns the project detail shape.

---

## DELETE `/project/delete-project/{project_id}/`

- **Auth:** Workspace owner/admin or the project PM.
- **Description:** Soft-delete the project. Memberships and milestones are
  retained but become inaccessible. Tasks in the project are soft-deleted
  with it.

### Sample Response

```json
{ "message": "Project deleted successfully." }
```

---

## GET `/project/list-members/{project_id}/`

- **Auth:** Project access rules.
- **Query:** `search` (user name/email), `page`, `page_size`.

### Sample Response Item

```json
{
  "id": "77777777-7777-4777-8777-777777777777",
  "project_id": "11111111-1111-4111-8111-111111111111",
  "user": {
    "id": "66666666-6666-4666-8666-666666666666",
    "email": "tunde@example.com",
    "first_name": "Tunde",
    "last_name": "Bakare",
    "photo": null
  },
  "workspace_role": "member",
  "role": "team_lead",
  "title": "Site engineer",
  "is_guest": false,
  "assigned_tasks": 0,
  "completed_tasks": 0,
  "on_time_rate": 0.0,
  "presence": "available",
  "presence_custom": null,
  "presence_until": null,
  "created_at": "2026-10-21T10:00:00Z",
  "updated_at": "2026-10-21T10:00:00Z"
}
```

`presence` is `offline` when the account has no live
[`/ws/` socket](realtime_docs.md).

---

## POST `/project/add-member/{project_id}/`

- **Status Code:** `201 Created`
- **Auth:** `can_manage`.
- **Description:** Add an active workspace member to the project with a role
  and optional title. Returns `409` for an existing member and `422` for a
  user who is not an active workspace member.

### Sample Payload

```json
{
  "user_id": "66666666-6666-4666-8666-666666666666",
  "role": "team_lead",
  "title": "Site engineer"
}
```

`role` defaults to `member`; `title` is at most 80 characters.

### Sample Response

Returns the project membership shape shown in `list-members`.

---

## DELETE `/project/remove-member/{project_id}/{membership_id}/`

- **Auth:** `can_manage`.
- **Description:** Remove a project member. The owner cannot be removed
  (`409`, "The owner cannot be removed from the project. Make someone else the
  owner first."). Removing a member with open assigned tasks returns `409`.
  The alternate owner is cleared if removed. The person is also taken off the
  plan's `accept_owners` and deliverable `reviewers`. Their task
  watcher/viewer rows for the project are soft-deleted.

### Sample Response

```json
{ "message": "Project member removed successfully." }
```

---

## PUT `/project/update-member/{project_id}/{membership_id}/`

- **Auth:** `can_manage`.
- **Description:** Change a member's role or title. Send only what changes;
  `""` or `null` clears the title.

### Sample Payload

```json
{ "role": "reviewer", "title": "QA lead" }
```

- Changing the owner's role away from `project_manager` returns `409`:
  "The owner is always a project manager. Make someone else the owner first."
- Giving the alternate owner another role clears `alternate_owner`.
- Losing a manager role removes them from plan owners/reviewers.

Returns the membership shape from `list-members`.

---

## Invitations

An invitation is an email and a role. It belongs to the project, not the
workspace, and nobody joins until they answer. The same person can be invited
to several projects. People already in the workspace (member or guest) can be
invited too.

The email links to `{app}/project-invite?token={token}` and lasts 7 days.

## POST `/project/invite-to-project/{project_id}/`

- **Status Code:** `201 Created`
- **Auth:** `can_invite`.
- **Errors:** `409` "This person is already on the project." or
  "This person was already invited."

### Sample Payload

```json
{ "email": "sam@client.com", "role": "reviewer" }
```

### Sample Response

```json
{
  "invite_id": "99999999-9999-4999-8999-999999999999",
  "email": "sam@client.com",
  "token": "…",
  "invite_url": "https://app.example.com/project-invite?token=…",
  "expires_at": "2026-12-11T09:00:00Z"
}
```

## POST `/project/resend-project-invite/{project_id}/{invite_id}/`

- **Auth:** `can_invite`.
- **Description:** New token, 7 more days, email sent again. The old link
  stops working. Returns the same shape as `invite-to-project`; `404` when
  the invitation is gone.

## DELETE `/project/cancel-project-invite/{project_id}/{invite_id}/`

- **Auth:** `can_invite`.
- **Sample Response:** `{ "detail": "Invitation cancelled." }` (404 if gone)

## GET `/project/list-my-invites/`

- **Auth:** signed in.
- **Description:** Every pending, unexpired invitation to my email from any
  workspace, newest first. A **plain array** (no pagination).

### Sample Response Item

```json
{
  "id": "99999999-9999-4999-8999-999999999999",
  "token": "…",
  "email": "sam@client.com",
  "role": "reviewer",
  "project_id": "11111111-1111-4111-8111-111111111111",
  "project_name": "Office move",
  "project_color": "#6658c0",
  "project_description": null,
  "workspace_id": "22222222-2222-4222-8222-222222222222",
  "workspace_name": "Acme Group",
  "invited_by": {
    "id": "44444444-4444-4444-8444-444444444444",
    "email": "chioma@example.com",
    "first_name": "Chioma",
    "last_name": "Okafor",
    "photo": null
  },
  "expires_at": "2026-12-11T09:00:00Z",
  "has_account": true
}
```

## GET `/project/get-invite-public/{token}/`

- **Auth:** none.
- **Description:** The same shape for one invitation. `404` when used or
  cancelled, `400` when expired.

## POST `/project/respond-invite/{token}/`

- **Auth:** accepting needs sign-in; declining does not (the link proves the
  email).
- **Payload:** `{ "accept": true }`

### Sample Response

```json
{ "project_id": "11111111-1111-4111-8111-111111111111", "workspace_id": "22222222-2222-4222-8222-222222222222" }
```

- Accepting with another account's email returns `403`
  "This invitation is for {email}."
- On accept, someone new to the workspace joins as an active member with
  `is_guest: true`, without admin approval, and gets the offered project role.
  An existing member keeps their membership.

## POST `/project/accept-invite-public/{token}/`

- **Status Code:** `201 Created`
- **Auth:** none.
- **Payload:** `{ "first_name": "Sam", "last_name": "Ade", "password": "…" }`
- **Description:** Create a verified account from the link and accept. `409`
  "You already have an account. Sign in to accept." when the email is taken.
  Returns the same `{ project_id, workspace_id }`.

---

## GET `/project/list-milestones/{project_id}/`

- **Auth:** Project access rules.
- **Query:** `page` (default 1), `page_size` (default 20, max 100).
- **Description:** List project milestones ordered by `position`, then
  `due_date`.

### Sample Response Item

```json
{
  "id": "55555555-5555-4555-8555-555555555555",
  "created_at": "2026-10-21T10:00:00Z",
  "updated_at": "2026-10-21T10:00:00Z",
  "name": "Discovery",
  "due_date": "2026-10-28",
  "position": 0,
  "task_count": 0,
  "completed_tasks": 0,
  "progress": 0.0
}
```

---

## POST `/project/create-milestone/{project_id}/`

- **Status Code:** `201 Created`
- **Auth:** Workspace owner/admin, project PM or alternate PM.
- **Description:** Create a milestone. `position` is optional and defaults to
  the next position.

### Sample Payload

```json
{
  "name": "Discovery",
  "due_date": "2026-10-28",
  "position": 0
}
```

### Sample Response

Returns the milestone shape shown in `list-milestones`.

---

## PUT `/project/update-milestone/{project_id}/{milestone_id}/`

- **Auth:** Workspace owner/admin, project PM or alternate PM.
- **Description:** Partial update of a milestone name, due date or position.

### Sample Payload

```json
{
  "name": "Discovery v2",
  "due_date": "2026-11-02",
  "position": 1
}
```

### Sample Response

Returns the milestone shape shown in `list-milestones`.

---

## DELETE `/project/delete-milestone/{project_id}/{milestone_id}/`

- **Auth:** Workspace owner/admin, project PM or alternate PM.
- **Description:** Soft-delete a milestone. Tasks that referenced it keep
  their other data and have `milestone_id` cleared.

### Sample Response

```json
{ "message": "Milestone deleted successfully." }
```

---

## Drafts of new projects

Drafts are author-only and their contents are never checked. The app makes the
id. The newest `updated_at` wins, so the timestamp is stored exactly as sent.

## GET `/project/list-drafts/{workspace_id}/`

- **Auth:** active workspace member.
- **Description:** My drafts in this workspace, newest first. A **plain
  array** of the stored bodies.

## PUT `/project/save-draft/{workspace_id}/{draft_id}/`

- **Auth:** active workspace member.
- **Description:** Create or replace one draft (upsert on author and id, so
  repeated saves of the same id always answer `200`, including a save after
  the draft was deleted). The body is arbitrary JSON, stored and returned
  untouched (with `id` set to the path id); its contents are never checked
  and `updated_at` is kept exactly as sent. One exception: a top-level
  `file_ids` array in the body (pictures pasted into the draft's text) is
  claimed on every save so the orphan sweep keeps them — unusable ids are
  silently skipped and never fail the save. Send the same ids again in
  `ProjectCreate.file_ids` when creating the project from the draft.

### Sample Payload / Response

```json
{
  "id": "pd_mb2k1x9qz",
  "updated_at": "2026-12-04T10:21:07.113Z",
  "step": 3,
  "name": "Office move",
  "outcome": "",
  "color": "#6658c0",
  "start": "2026-12-07",
  "due": "",
  "visibility": "public",
  "mode": "Intermediate",
  "owner": "44444444-4444-4444-8444-444444444444",
  "team": [
    { "id": "44444444-4444-4444-8444-444444444444", "role": "project_manager", "title": "" }
  ],
  "invites": [{ "email": "sam@client.com", "role": "reviewer" }],
  "confirmers": ["55555555-5555-4555-8555-555555555555"],
  "confirm_rule": "any",
  "base": null,
  "plan": {}
}
```

## DELETE `/project/delete-draft/{workspace_id}/{draft_id}/`

- **Auth:** active workspace member.
- **Description:** Delete one draft. Answers `200` even when it is already gone.

### Sample Response

```json
{ "message": "Draft deleted." }
```

---

## Project plan, reviews, files and automations

The plan endpoints are documented in
[project_plans_docs.md](project_plans_docs.md). They include
`deliverable-action`, `upload-file`, `run-automations`, the new save rules,
money hiding and the automation engine.

Unexpected server errors answer `500 {"detail": "Internal server error."}`
and, like every other answer, carry the CORS headers, so browsers can read
them instead of reporting a network failure.
