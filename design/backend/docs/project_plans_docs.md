# Project Plans, Templates and Leave API Documentation

Source: `tms/projects/routers.py`, `tms/projects/plan_service.py`

**Prefix:** `/project`

Project plans are normalized node graphs (`project_plans` +
`project_plan_nodes`) rather than JSON documents. Nested collections such as
task dependencies, comments, evidence, baselines and budget entries are child
rows with a `parent_id`; their order is preserved with `position`.

All endpoints require `Authorization: Bearer <JWT>` and active workspace
membership. A plan may be edited by the project owner, alternate owner, or a
workspace owner/admin.

## Plan object

The plan payload follows the v4 UI contract:

```json
{
  "project_id": "11111111-1111-4111-8111-111111111111",
  "version": 2,
  "mode": "Simple",
  "outcome": "Launch the site",
  "brief": "A short brief",
  "accept_owner": "user-id",
  "accept_owners": ["user-id", "another-user-id"],
  "accept_rule": "any",
  "start": "2026-11-19",
  "template": null,
  "draft": false,
  "closed": false,
  "closed_at": null,
  "closeout": null,
  "migrated": false,
  "demo": false,
  "review_days": 7,
  "override": null,
  "deliverables": [],
  "tasks": [],
  "milestones": [],
  "baselines": [],
  "risks": [],
  "changes": [],
  "gates": [],
  "decisions": [],
  "budget": {"cap": 0, "remaining": 0, "entries": []},
  "cost_baseline": null,
  "benefits": [],
  "activity": [],
  "automations": ["AUTO-01", "AUTO-02"],
  "runs": [],
  "bookings": [],
  "snapshots": [],
  "files": [],
  "documents": []
}
```

`mode` is `Simple`, `Intermediate` or `Advanced`.

### Field contract

| Field | Shape |
| --- | --- |
| `activity[]` | `{ id?, at, who, text, narrative?, facts? }`, newest first; `text` is always a string |
| `automations` | list of enabled rule keys, e.g. `["AUTO-01", "AUTO-02"]` |
| `runs[]` | `{ at, rule, key, skipped, result }` automation run history |
| `bookings[]` | `{ id, skill, hours, status }` |
| `snapshots[]` | `{ id, at, narrative, facts }` |
| `files[]` | `{ id, name, deliverable?, version, by, at }` |
| `documents[]` | backwards-compatible alias of `files[]` |
| `budget` | `{ cap, remaining, revenue?, revenue_basis?, entries[] }` |
| `tasks[].deps[]` | `{ id, type: "FS"\|"SS"\|"FF"\|"SF", lag }` |
| `tasks[].checklist[]`, `comments[]`, `history[]` | always arrays, never null |
| `tasks[].task_id` | the real task this row created, or null |
| `tasks[].due` | its planned finish (from the working-day schedule) |
| `tasks[].early_start` | `true` when a manager let it start early, otherwise `false`/`null` (older plans may still send `{ by, at, reason }`; it is read back as `true`) |
| `tasks[].effort` | a number or null |
| `deliverables[].reviewers[]` | this deliverable's own reviewers |
| `deliverables[].approvals[]` | `{ by, at }` for this review round |
| `deliverables[].evidence[]` | `{ name, at, file_id?, url? }` |
| `files[]`, `documents[]` | also carry `file_id` and `url` |
| `benefits[]` | also `owner` and `status` |
| `accept_owners[]` | everyone who confirms the project's work; `accept_owner` is the first |
| `accept_rule` | `any` or `all` |

`update-plan` accepts `automations` either as a key list or as a
`{rule: boolean}` map, and accepts `files` (preferred) or the legacy
`documents` key. The read response always returns both aliases.

## GET `/project/get-plan/{project_id}/`

Returns the plan. If the project has no plan yet, a `Simple` plan is created
from the project and its current tasks.

## PUT `/project/update-plan/{project_id}/`

```json
{
  "base_version": 2,
  "plan": {
    "mode": "Simple",
    "outcome": "Launch the site",
    "deliverables": [],
    "tasks": [],
    "milestones": [],
    "risks": [],
    "changes": [],
    "gates": [],
    "decisions": [],
    "budget": {"cap": 0, "entries": []},
    "benefits": [],
    "activity": [],
    "automations": ["AUTO-01"],
    "runs": [],
    "bookings": [],
    "snapshots": [],
    "files": [],
    "documents": []
  },
  "file_ids": ["aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"]
}
```

`file_ids` (beside `base_version`/`plan`) claims pictures pasted into the
plan's text fields (weekly report `snapshots[].narrative`,
`deliverables[].accept`, `outcome`). It is only claimed once the new
version has been saved successfully.

The whole graph is replaced transactionally and `version` increments by one.
A stale `base_version` returns **409**; reload `GET /project/get-plan/` and
retry. The first save after plan creation accepts `base_version: 1`.
The response is typed as `ProjectPlanRead` in the OpenAPI spec; unknown
fields are preserved for forward compatibility.

Budget rules are enforced on every save: `budget.cap` and every budget entry
`amount` must be zero or more. Negative values return **422** with
`"Budget must be zero or more."` or
`"Cost entry amounts must be zero or more."`.

A plan row linked to a completed or closed real task is pinned to its final
state (`done` / `cancelled`): a save that sends it back to `doing` keeps it
`done` (or `cancelled`) instead of leaving the plan and task disagreeing.
Reopen the task from the task workflow if it really needs to move again.

Closing a project with `closed: true` is refused with **409**
`"Resolve the review of '<deliverable>' before closing the project."` while
any deliverable is still `submitted`.

### Task rows

```json
{
  "id": "client-task-id",
  "title": "Write the copy",
  "deliverable": "design",
  "owner": "user-id",
  "duration": 3,
  "effort": 12,
  "start": "2026-11-20",
  "state": "todo",
  "deps": [{"id": "another-task-id", "type": "FS", "lag": 0}],
  "blocker": null,
  "checklist": [{"text": "Draft", "done": false}],
  "comments": [],
  "history": []
}
```

`state` is `todo`, `doing`, `blocked`, `done` or `cancelled`.

### Publishing

Sending `"draft": false` publishes the plan. For every `tasks[]` row with an
owner that is an active workspace member, the server creates or updates a real
project task:

- `project_id` is set and the assignee is the plan owner;
- title, description, start and due dates come from the plan row;
- the plan node and task are linked (`task_id` is returned on the plan task);
- the task has no approver, ever: plan work has no approval of its own
  anywhere, because the deliverable is what gets reviewed. The assignee
  completes it directly (`can_complete`), including from My tasks.
  Republishing carries no approver over, except on a task already
  submitted for approval, which keeps its approver until its
  deliverable is accepted;
- row states are applied to the real task (see the sync table below).

Republishing preserves the link by plan task `id`, so it updates the same task
instead of creating a duplicate. Reassigning the owner in a published plan
moves the real task to the new assignee, and the task appears in that person's
`list-tasks?scope=mine`. One published save that gives someone several tasks
sends them a single `project_update` message ("{first name} gave you {n}
tasks on '{project}'.") instead of one message per task; nothing is sent
while the plan is a draft, and nobody is told about their own changes.

### Plan rows and My tasks stay in sync

Both directions follow the same mapping:

| Plan row | Real task | | Real task | Plan row |
| --- | --- | --- | --- | --- |
| `todo` | `not_started` | | `not_started` | `todo` |
| `doing`, `blocked` | `in_progress` | | `in_progress`, `returned` | `doing` |
| `done` | `completed` (no approval step) | | `submitted`, `completed` | `done` |
| `cancelled` | `closed` | | `closed`, deleted | `cancelled` |

A `blocked` row stays `blocked` while its task is `not_started` or
`in_progress`. A task submitted from My tasks stays `submitted` even though
its row is `done`; accepting the deliverable completes it. The owner follows
in both directions (plan save, task reassign). Removing a row from the plan
closes its real task.

**Order.** A task whose dependencies are not `done`/`cancelled` cannot start
from My tasks (list and detail alike) or move to `doing`/`done` in the plan
(`409` "'{task}' waits for '{earlier task}'. A project manager can let it
start early."; the task's `permissions.can_start` is `false` and
`permissions.waiting_on` names the earlier task). Draft plans impose the
same order. Saving `early_start: true` on the row lets it start. Family
workspaces have no order.

**Closed plans.** Once a plan is saved with `closed: true`, its tasks do not
move: `can_start`/`can_submit`/`can_complete` are `false` and the task
actions answer `409` "This project is closed.". Reopening the plan lets them
move again.

## PUT `/project/update-plan-task/{project_id}/{task_id}/`

Lets the person a plan task is for move their own task without replacing the
whole plan. Managers who can already edit the plan may also call it.

```json
{
  "base_version": 12,
  "task": {
    "state": "doing",
    "blocker": null,
    "checklist": [{"text": "Call the client", "done": true}],
    "comments": [
      {"who": "user-id", "at": "2026-11-27", "text": "Started"}
    ],
    "history": [{"at": "2026-11-27", "text": "todo → doing"}]
  },
  "log": "Request KYC documents: doing"
}
```

- `{task_id}` is the plan task id (the `id` in `tasks[]`).
- Only `state`, `blocker`, `checklist`, `comments` and `history` change;
  dependencies, owner, dates and every other node stay untouched. Omitted
  keys are left alone.
- `log` is optional (max 500) and is appended to the plan's `activity` as
  `{at, who: caller, text}`.
- A stale `base_version` returns **409** and writes nothing; `version`
  increments on success. The response is the whole plan (`get-plan` shape).
- The task owner gets `403 {"detail": "Only the person this task is for can
  update it."}` unless they are also a plan editor.
- If the plan task is linked to a real task (published plans), the caller must
  be that task's assignee (or a plan editor). A plan node whose owner was
  reassigned on the real task cannot move it. States apply through the sync
  mapping above: `doing` starts the task, `done` completes it without an
  approval (no "submitted for review" message), `todo`/`cancelled` move it
  back to `not_started`/`closed`. Terminal tasks are never rewound. Moving a
  row out of order answers the same `409` as My tasks, and any state change
  on a closed plan answers `409` "This project is closed.".
- After every successful save on a **published** plan, the plan's enabled
  automations run exactly as after `update-plan`: saving a blocker tells
  the person named in `blocker.owner` straight away (AUTO-03, once), and
  finishing a task tells whoever was waiting for it (AUTO-06). Draft
  plans run nothing. `version` still increases by exactly 1.

## GET `/project/list-plans/{workspace_id}/`

Returns an array of plans for the portfolio view.

## GET `/project/list-leave/{workspace_id}/`

Read-only resource leave windows:

```json
[
  {
    "id": "22222222-2222-4222-8222-222222222222",
    "user": "33333333-3333-4333-8333-333333333333",
    "start": "2026-11-24",
    "end": "2026-11-28",
    "reason": "Annual leave"
  }
]
```

## Templates

### GET `/project/list-templates/{workspace_id}/`

```json
[
  {
    "id": "44444444-4444-4444-8444-444444444444",
    "key": "website",
    "name": "Website build",
    "purpose": "Launch a site",
    "mode": "Simple",
    "icon": null,
    "budget": null,
    "roles": ["Designer", "Developer"],
    "deliverables": [
      {
        "name": "Design",
        "phase": "Design",
        "key": "design",
        "role": "Designer",
        "after": null,
        "milestone": "M1",
        "accept": "owner",
        "budget": 1200,
        "tasks": [
          {"title": "Wireframes", "duration": 2}
        ]
      }
    ],
    "risks": [{"title": "Late content", "next": "Chase weekly"}],
    "automations": ["Weekly status"],
    "custom": true,
    "created_by": "55555555-5555-4555-8555-555555555555"
  }
]
```

### POST `/project/save-template/{workspace_id}/`

Owner/admin only. Send the same shape; `id` updates an existing template,
omitting it creates one. A new template whose `key` is already used in the
workspace returns **409**; send the existing `id` to update it instead.

The whole document is stored and returned exactly as sent, including
`deliverables[].key/role/after/milestone/accept/budget/tasks[]`, `risks` and
`automations`. Templates saved before this change keep working: their
deliverables are returned with `null` metadata and `tasks: []`.

### DELETE `/project/delete-template/{template_id}/`

Owner/admin only. Soft-deletes the template.

---

## Saving rules

Every save sends `base_version`. When it is not the current version the API
answers **409** and writes nothing:

```json
{ "detail": "Someone changed this project meanwhile. Refresh and try again." }
```

This applies to `update-plan`, `update-plan-task` and `deliverable-action`.
Every successful save adds 1 to `version`.

### Who may change what

`update-plan` compares the sent plan with the stored one:

| Permission | May change |
| --- | --- |
| `can_manage` | anything |
| `can_edit_money` | `budget`, and cost-related `changes` (change requests with `impact.cost`, including creating one or approving the budget move) |
| `can_decide` | `changes`, `gates`, `decisions` (approving a change may also touch what it applies to) |
| `can_lead` | tasks inside deliverables they own, but not `early_start` |
| everyone | their own tasks' `state`, `blocker`, `checklist`, `comments`, `history` |

Anything else is `403`: "Your role on this project can’t make this change.
Ask a project manager."

### Money

Without `can_see_money`, `get-plan`, `list-plans` and every response that
returns a plan send an empty budget:

```json
"budget": { "cap": 0, "remaining": 0, "revenue": null, "revenue_basis": null, "entries": [] },
"cost_baseline": null
```

When such a person saves, the stored money is put back before comparing and
saving, so it is never lost.

`budget.cap` and budget-entry amounts (actual/expense and commitment entries)
must be zero or more; negative values are rejected with `422`. Both ways an
app can change a budget — saving `budget` directly on Intermediate plans and
approving/creating a cost change request on Advanced plans — are allowed for
anyone with `can_edit_money`.

### Creating a project

A new project arrives as three calls: `create-project`, `update-plan` with
`draft: true`, then `update-plan` with `draft: false` (publishing). While
`draft` is true there are no real tasks, no notices and no automations.

After every save, in order: the real tasks are updated, people are told, the
automations run, and the plan as it is now is returned.

## Reviews

### Who confirms the work

- **Who is asked:** the deliverable's `reviewers`; else the plan's
  `accept_owners`; always without the deliverable's owner. If that leaves
  nobody: `accept_owner` or another project manager. If there is nobody else:
  the owner, because they work alone.
- **How many:** everyone when `accept_rule` is `all` and the plan is not
  `Simple`; otherwise one is enough.
- Nobody confirms their own work. Moving a deliverable to `accepted` with its
  owner as `accepted_by`, while someone else could have been asked, returns
  `409` "Someone else needs to accept this: it is your own work."
- On every save each deliverable's `reviewer` is set to the first person asked.

## POST `/project/deliverable-action/{project_id}/{deliverable_id}/`

Returns the saved plan.

```json
{ "base_version": 12, "action": "submit", "reason": null, "name": null, "file_id": null }
```

| `action` | Who | Changes | Errors |
| --- | --- | --- | --- |
| `submit` | The deliverable's owner, anyone with a task in it, or `can_manage` | `state: submitted`, `submitted_by`, `submitted_at`, `return_reason: null`, `approvals: []` | `409` "Finish its tasks before submitting." while a task is open; `409` "This was already submitted." |
| `accept` | Anyone asked who has not answered, or a project manager standing in | Adds to `approvals`; when settled: `state: accepted`, `accepted_version`, `accepted_at`, `accepted_by`, and a decision | `403`; `409` "This isn’t waiting for review any more." |
| `return` | The same people | `state: returned`, `approvals: []`, `return_reason` | `422` "Say what needs to change." without a reason |
| `evidence` | The same as `submit` | Adds `{ name, at, file_id, url }` to `evidence` and a row to `files`; an accepted deliverable becomes `changed` with `version + 1` | `422` without a name |

The decision is
`{ id, title: "Accept {name}", status: "decided", decision: "Approved", by, at, version }`
where `version` is the deliverable's `version` (the same number as
`accepted_version`), not the plan's. `accept` always stays the criteria text
that was saved; who accepted is in `approvals[]` and `accepted_by`. Each
action adds a deliverable `history` line and a plan `activity` line.

## POST `/project/upload-file/{project_id}/`

Multipart, field `file`. Evidence and project documents. Anyone on the
project except viewers may upload, and project managers. Same size limit as a
task attachment.

```json
{
  "file_id": "…",
  "url": "http://testserver/file/view/…/",
  "file_name": "rota.pdf",
  "file_size": 48211,
  "content_type": "application/pdf"
}
```

`url` is the lasting `/file/view/{id}/` address. A file is in use once a
plan's `evidence` or `files` has its `file_id`.

The Approvals number (`get-task-summary` → `review.waiting`) also counts
submitted deliverables of published plans where my answer is still needed,
excluding deliverables and tasks on draft or closed plans. Closing a project
while a deliverable is still waiting returns `409`
`"Resolve the review of '<name>' before closing the project."`. Deliverables
left submitted on already-closed projects were returned with reason
`"Project closed."` by the round 6 data repair.

## Plan tasks in My tasks

Publishing makes one real task per plan row (`type: project`) and stores its
id in `task_id`. Dates follow the working-day schedule, so late work shows as
overdue instead of everything being due today.

| My tasks | Plan | Plan | My tasks |
| --- | --- | --- | --- |
| `not_started` | `todo` | `todo` | `not_started` |
| `in_progress`, `returned` | `doing` | `doing`, `blocked` | `in_progress` |
| `submitted`, `completed` | `done` | `done` | `completed`, without an approval |
| `closed`, `deleted` | `cancelled` | `cancelled` | `closed` |

The deliverable is what gets confirmed, so finishing a plan task never asks
for a second approval. A task whose earlier work is not finished cannot move to
`doing` or `done`: `409` "'{task}' waits for '{earlier task}'. A project
manager can let it start early." A project manager allows it by saving
`early_start` on the row. Family workspaces have no order.

A completed or closed real task pins its plan row to `done` / `cancelled`.
Later `update-plan` or `update-plan-task` saves cannot move that row back to
`doing` while the real task stays completed.

## Automations

`plan.automations` lists the rules that are on. They run after every save of a
published plan (`update-plan` and `update-plan-task` alike) and once each
morning per workspace. Each event's key is kept
in `plan.runs`, so nobody is told the same thing twice.

| Rule | From level | When |
| --- | --- | --- |
| AUTO-01 | Simple | A task is due within 2 working days |
| AUTO-02 | Simple | Submitted work has waited 1 working day |
| AUTO-03 | Simple | A task is blocked; again on its check date |
| AUTO-04 | Simple | Every required deliverable is accepted |
| AUTO-05 | Simple | Each week from the second week (saves a snapshot) |
| AUTO-06 | Simple | Everything a task waited for is done |
| AUTO-07 | Intermediate | Submitted work has waited 3 working days |
| AUTO-08 | Intermediate | The forecast reaches 80% of the budget, again above 100% |
| AUTO-09 | Intermediate | Someone is booked over their hours this week |
| AUTO-12 | Intermediate | A milestone is reached |
| AUTO-13 | Advanced | A milestone is expected late |
| AUTO-14 | Advanced | A gate asks for a decision |
| AUTO-16 | Advanced | A benefit is due to be measured, also after closing |

A rule runs only at its level or above. AUTO-10, 11, 15, 17 and 18 are
ignored in old plans.

## POST `/project/run-automations/{project_id}/`

`can_manage` only (`403` otherwise). `{ "rule": "AUTO-01" }` runs that rule
now, even when it is off; `null` or no body runs all that are on. Returns the
saved plan.

Rules also run automatically after every save of a published plan
(`update-plan` and `update-plan-task`), and once
each morning (workspace time) for every published plan — closed plans
included, for AUTO-16. Each run is recorded in `runs[]` with its event key,
so nobody is told the same thing twice. Messages are `project_review` for
deliverable events, else `project_update`, with text "{project}: {sentence}".
