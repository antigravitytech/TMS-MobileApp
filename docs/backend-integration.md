# Backend integration

What each feature reads and writes when the app runs with `DATA_SOURCE=live`, and what is still missing. The API contract is in `design/backend/docs/`; the web sample (`web_sample/web/src/features/`) shows the same flows in React.

Every integrated feature follows the same layers: screen → Riverpod controller → repository. The repository provider returns the live implementation from `environmentProvider` when `DATA_SOURCE=live`. Live repositories send requests through `NetworkCallsRepository`, which attaches the token and maps errors to `AccountFailure`. A 401 signs the user out through `AccountSession.expire`. Newer controllers wrap requests in `guardSession(ref, …)` from `account_session.dart`.

## Birthdays

**Code:** [`lib/modules/birthdays/`](../lib/modules/birthdays/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/birthday.dart` | `BirthdayPerson` (colleagues, only `MM-DD`), `BirthdayEntry` (calendar entries for people without an account), `BirthdayCalendar`, and the card styles' API `theme` and `sticker` values. |
| Repository | `data/birthdays_repository.dart` with `live_birthdays_repository.dart` | `BirthdaysRepository` and `birthdaysRepositoryProvider`. |
| Controller | `application/birthdays_controller.dart` | `birthdaysProvider` loads the calendar and leaves the signed-in user out of the colleague list. It sends cards and marks entries, updating the screen in place. `birthdayWorkspaceProvider` gives the workspace: the active live workspace. |
| Screen | `presentation/birthdays_screen.dart` with `widgets/birthday_overview.dart` and `widgets/birthday_card_sheet.dart` | Month strip, today's cards, Coming up, and the card sheet, with loading, error ("Try again") and empty states. |

### Live mode

| Screen action | Endpoint |
|---|---|
| Month strip, Today, Coming up | `GET /birthday/get-calendar/{workspace_id}/` (members and entries) |
| "You!" card and its card count | `GET /birthday/get-feed/{workspace_id}/` (`mine_is_today`, `wishes_received`) |
| Send a card | `POST /birthday/send-wish/{user_id}/` `{ "message", "theme", "sticker" }` |
| Mark as wished | `POST /birthday/celebrate-entry/{entry_id}/` |

- **Card styles:** the sheet's five styles map to confetti/party, cake/cake, bloom/heart, fireworks/sparkles and sparkle/bouquet.
- **Errors:** a broken response is an `AccountFailure` and shows the error state. Provider retry is off.
- **Routing:** `birthdays` is on the live router allowlist.

### Tests

[`test/modules/birthdays/birthdays_test.dart`](../test/modules/birthdays/birthdays_test.dart) covers:

- **Live loading:** calendar and feed requests, with the caller filtered out.
- **Live actions:** the send-wish body (trimmed message, theme, sticker) and the celebrate call.
- **Live errors:** a broken response shows the error state.

### Not yet integrated

- Adding, editing or deleting calendar entries (`save-entry`, `delete-entry`). The mobile design has no screens for these. Your own birthday is set in Settings › Birthday (see [Settings](#settings)).
- Tapping a `birthday_today` notification only marks it read. It doesn't open Birthdays yet.

## Tasks

**Code:** [`lib/modules/tasks/`](../lib/modules/tasks/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/task.dart`, `task_draft.dart`, `task_detail.dart` | `TaskItem` with typed status (including `closed`), priority, type and the server's permissions (`can_edit`, `can_delete`, `can_change_due_date`, `can_close`, `can_toggle_checklist` among them). Also people, comments with likes, activity, files, list results, New task options and drafts, and `TaskDetail` (checklist and watchers). |
| Repository | `data/tasks_repository.dart` with `live_tasks_repository.dart`, `task_edits_repository.dart` and `live_task_edits_repository.dart` | `TasksRepository` and `tasksRepositoryProvider`; `TaskEditsRepository` and `taskEditsRepositoryProvider` for changes after creation. |
| Controllers | `application/tasks_controller.dart` | `tasksListProvider(scope)`, `openedTaskProvider` (opened task plus start, submit and complete), `taskActivityProvider`, `taskCommentsProvider`, `taskFilesProvider`, `taskOptionsProvider` and `createTaskProvider`. `openedTaskProvider` also edits, moves the target date, closes, reopens, duplicates and deletes; `taskCommentsProvider` likes and deletes comments. `application/task_checklist_controller.dart`: `taskDetailProvider` (checklist with optimistic ticks), `deleteTaskFileProvider` and `requestTaskAccessProvider`. |
| Screens | `presentation/tasks_screen.dart`, `task_detail_screen.dart`, `task_forms.dart`, `family_task_form.dart` and their widgets | Tasks list, task detail and New task. |
| New task by workspace | `application/family_task_composer.dart`, `application/individual_task_extras.dart` | `NewTaskScreen` follows the active workspace kind, as the web composer does. **Family:** chore, homework, errand or reminder for one or more people (title gets the kind's emoji; homework is high priority and, with "A parent checks it", carries a note). **Individual:** the owner's own task with no type, assignee or confidentiality; listed emails are invited through `POST /people/bulk-invite/{workspace_id}/` after the task is created, and a new client is added to the Clients space module. **Business and Specials:** the full form; Church titles it "New assignment". |

**Minimal loading:**

- **Opening a task:** tapping one passes the `TaskItem` to the detail screen. Opening it makes no request; `get-task` runs only when the Details tab shows the checklist.
- **Tabs:** Activity, Comments and Files each load only when that tab is shown.
- **Actions:** start, submit and complete replace the opened task with the copy the server returns, so nothing is fetched again. The task lists are refreshed in the background.
- **New task:** its options (members, projects, teams) load once per session.

### Live mode

| Screen action | Endpoint |
|---|---|
| Tabs (My tasks, My requests, Team, All) | `GET /task/list-tasks/{workspace_id}/?scope=…&sort_by=status&sort_dir=asc&page=…&page_size=20`, a page at a time as the list scrolls. Sorting by status puts open work before completed tasks. |
| Tab counts | `GET /task/get-summary/{workspace_id}/` (`tabs`) |
| Activity tab | `GET /task/list-activity/{task_id}/?order=newest` |
| Comments tab / send | `GET /task/list-comments/{task_id}/?order=oldest`, `POST /task/add-comment/{task_id}/` `{ "kind": "general", "body", "mentioned_user_ids" }`. Typing `@` suggests members; the ids sent are the people picked whose `@Name` is still in the text. |
| Returned banner | `GET /task/get-task/{task_id}/` (`latest_return_note`), shown above the actions on a returned task with who returned it |
| Description images | None. Markdown images (`![alt](url)`) in the description show inline; `http` links are upgraded to `https` because phones block cleartext. Tapping opens the browser. |
| Files tab | `GET /task/list-attachments/{task_id}/`; attach with `POST /task/upload-attachment/{task_id}/` (multipart `file`); delete with `DELETE /task/delete-attachment/{task_id}/{attachment_id}/` for the uploader or an editor, after confirmation |
| Start / Submit for review / Mark complete | `POST /task/start-task/…`, `POST /task/submit-task/…` `{ "note" }` (the sheet requires a note, as the web does), `POST /task/complete-task/…` |
| Edit details (⋯ menu) | `PUT /task/update-task/{task_id}/` with the changed `title`, `description` (blank sends `null`) and `priority` |
| Who can see this | `PUT /task/update-task/{task_id}/` `{ "visibility": "public" \| "confidential", "visible_to": [user ids] }`; the assignee, assigner and approver always see it, so they aren't sent |
| Change target date | `POST /task/change-due-date/{task_id}/` `{ "due_date": "YYYY-MM-DD", "reason" }`; the sheet requires a reason and offers today onwards |
| Duplicate | `POST /task/duplicate-task/{task_id}/`; the copy opens |
| Close task (assigner, before approval) | `POST /task/close-task/{task_id}/` `{ "reason" \| null }`. The backend docs don't list this route; the app follows the web and shows it only when the server sends `can_close`. |
| Reopen (completed or closed, editor) | `POST /task/reopen-task/{task_id}/` `{ "reason" \| null }`, from the ⋯ menu or the footer button |
| Delete | `DELETE /task/delete-task/{task_id}/` after confirmation; the screen closes |
| Details tab checklist and watchers | `GET /task/get-task/{task_id}/` (`checklist`, `watchers`); `POST /task/add-checklist-item/{task_id}/` `{ "text", "position" }`, `PUT /task/update-checklist-item/{task_id}/{item_id}/` `{ "text", "is_done", "position" }`, `DELETE /task/delete-checklist-item/{task_id}/{item_id}/`. Ticks show at once and go back if refused. |
| Comment like / delete | `POST /task/toggle-comment-like/{task_id}/{comment_id}/` (optimistic); `DELETE /task/delete-comment/{task_id}/{comment_id}/` for the author or an editor |
| Confidential task from a notification | a `403` from `get-task` opens the locked sheet; Request access sends `POST /task/request-access/{task_id}/` |
| New task options | `GET /workspace/list-members/{workspace_id}/?status=active`, `GET /project/list-projects/…`, `GET /team/list-teams/…` |
| Create | `POST /task/create-task/{workspace_id}/`. Business and Specials send one assignee; Family sends everyone picked in `assignee_ids` with `start_date` today. Recurring tasks are sent as `repeat_frequency: weekdays`, `due_time: 17:00`, matching the design's "every weekday by 5:00 pm". |

**List behaviour:**

- The status chips, the priority and project filters and the sort all apply to the loaded tab, so changing them makes no request.
- Tasks are grouped by their due date: overdue, today, upcoming and done.

**Detail actions:** the main button follows the server's `permissions`: Start task, then Submit for review or Mark complete, or Reopen on a finished task the user can edit. Otherwise it shows the state, for example "Waiting for {assigner}". The header's ⋯ menu lists only the actions the permissions allow.

**Errors:** a failure shows an error state with "Try again", or a toast. Provider retry is off.

**Routing:** `tasks`, `task` and `newTask` are on the live router allowlist.

### Tests

[`test/modules/tasks/tasks_repository_test.dart`](../test/modules/tasks/tasks_repository_test.dart) covers:

- **Live lists:** the list query and tab counts.
- **Live detail:** opening a task makes no request, and each tab makes only its own request.
- **Live actions:** the comment body and submitting with the server copy.
- **New task:** options and the create payload, including a Family task for several people with a start date.
- [`test/modules/tasks/new_task_by_workspace_test.dart`](../test/modules/tasks/new_task_by_workspace_test.dart): Family, Individual and Business each get their own New task form.
- **Errors:** a broken list response shows an error.
- [`test/modules/tasks/task_text_helpers_test.dart`](../test/modules/tasks/task_text_helpers_test.dart): `@` mention suggestions and ids, and description images.
- [`test/modules/tasks/task_edits_test.dart`](../test/modules/tasks/task_edits_test.dart): every edit request and body, and a widget run through the ⋯ menu (edit, checklist tick, delete).

### Not yet integrated

- **Web list tools:** saved views, multi-select bulk update and delete, and the board and calendar views are on the web's Tasks page only.
- **Not used by the web either:** adding or removing watchers, task links, reviewing access requests, and moving or reassigning a task after creation.
- Picking an existing client on an Individual task only adds a "Client: name" line to the description; the task API has no client field. The web prototype doesn't link it either.
- **Server gap (test report, 8 Dec):** once a task is submitted, the server stops moving its due date forward, so a submitted task can show an old due date. The app shows the server's `due_date` as is.

## Home (business dashboard)

**Code:** [`lib/modules/home/`](../lib/modules/home/). The live dashboard is `presentation/live_home_screen.dart` plus `widgets/live_business_home.dart`, with `data/live_home_repository.dart` and `application/live_home.dart`.

`LiveHomeScreen` is the live Home.

### Live mode

`LiveHomeRepository.load` requests every section in parallel. A failed section is listed in `failed` and the rest of the dashboard still shows. A 401 signs the user out.

| Section | Endpoint |
|---|---|
| Workspace name, my context | `GET /workspace/get-workspace/{id}/`, `GET /people/my-context/{id}/` |
| Due today / overdue / to review chips | `GET /task/get-summary/{id}/` |
| Due today list | `GET /task/list-tasks/{id}/?scope=mine&due=today&sort_by=due` |
| Coming up | `GET /task/list-tasks/{id}/?scope=mine&due=week&sort_by=due` |
| Awaiting your review | `GET /task/list-approvals/{id}/?sort=oldest&page_size=10` |
| Birthday banner | `GET /birthday/get-feed/{id}/` |
| Daily report | `GET /routine/list-my-routines/{id}/`, `GET /routine/get-routine/{routine_id}/`, `POST /routine/submit-log/{routine_id}/` `{ occurrence_date, answers, files?, file_ids? }`, `POST /routine/upload-attachment/{routine_id}/` (multipart `file`, only when `allow_attachments`), `POST /file/upload/{id}/` (an image placed in an answer as `![name](url)`) |
| Team today | `GET /routine/list-summaries/{id}/?days=1` |
| Chat tab badge | `GET /chat/get-unread-summary/{id}/` |
| Bell badge | `GET /notification/get-unread-count/{id}/` |

**Log report sheet** (`presentation/widgets/report_log_sheet.dart`, `report_log_fields.dart`, state in `application/report_log.dart`) follows the web `RoutineLogDialog`: the routine title with “Today · due 5:00 PM”, a catch-up banner for an earlier day (the button becomes Log late), questions in `position` order with a red asterisk on required ones, long and short answers with an Image action, numbers, choice chips and a 1–5 rating, and Attach files (optional) with removable rows. Blank answers are left out; number and rating answers are sent as numbers. **Gap:** the routines doc doesn't list `file_ids` on `submit-log`. The app sends it as the web does, so the backend should confirm that it binds inline images; otherwise they stay orphaned uploads. Pasting a screenshot from the clipboard isn't supported; the image is picked from the gallery.

Home refreshes every 60 s while it's on screen and the app is in the foreground. Pull to refresh also reloads it.

**Shared actions:** Home doesn't keep its own copies of these actions.

| Action | Goes through | What else happens |
|---|---|---|
| Approve or return a review card | `TasksRepository.approve` / `returnTask` | The Approvals queue and task lists refresh. |
| Send a card from the birthday banner | `BirthdaysRepository.sendWish` | Uses the API's default card: no message, `confetti`, `cake`. |

**Navigation:**

- **Due today and Coming up cards:** open the task detail with the row Home already loaded, through `taskItemFromJson`. No request is made.
- **Section links:** "View all" opens Tasks, and "Open queue" opens Approvals.
- **Bottom tabs:** My tasks and Approvals open those screens. Chat opens Chat, and More opens Account.

### Tests

- [`test/modules/home/live_dashboard_test.dart`](../test/modules/home/live_dashboard_test.dart):
  - every section is requested with the workspace scope;
  - a failed section leaves the rest of the dashboard showing;
  - a 401 signs the user out;
  - the conversation list is no longer requested.
- [`test/modules/home/live_home_actions_test.dart`](../test/modules/home/live_home_actions_test.dart): review decisions and birthday cards go through the Tasks and Birthdays endpoints, and a dashboard task opens without a request.

## Approvals

**Code:** [`lib/modules/approvals/`](../lib/modules/approvals/), using the Tasks repository (`TasksRepository.approvals`, `submissionNote`, `approve` and `returnTask`).

| Layer | File | Role |
|---|---|---|
| Model | `tasks/domain/task.dart` | `ReviewQueue`: submitted tasks plus the average review time and this week's approved and returned counts. `TaskItem` also carries `submittedAt`, `round` and `fileCount`. |
| Controller | `application/approvals_controller.dart` | `approvalsProvider` loads the queue. `approve` and `returnTask` remove the card and update the counters locally. `reviewNoteProvider(task)` loads one card's submission note. |
| Screen | `presentation/approvals_screen.dart` with `widgets/review_card.dart` and `widgets/review_actions.dart` | Stats row, sort and filter chips, the swipeable card, and the Return sheet. |

**Minimal loading:**

- **Queue and stats:** loaded once.
- **Decisions:** approving or returning removes the card and updates the counters locally; the queue isn't fetched again.
- **Submission note:** `TaskRead` doesn't carry the note, so `get-task` is called only for the card on screen.
- **Open task:** passes the task to the detail screen, so it opens without a request.
- **Filters:** the people and project choices come from the tasks in the queue, and sorting is done on the loaded queue.

### Live mode

| Screen action | Endpoint |
|---|---|
| Queue | `GET /task/list-approvals/{workspace_id}/?sort=oldest&page_size=100` |
| Stats (avg review, approved, returned) | `GET /task/get-summary/{workspace_id}/` (`review`) |
| Card note | `GET /task/get-task/{task_id}/` (`latest_submission_note`) |
| Project work waiting for you | `GET /project/list-plans/{workspace_id}/`, `GET /project/list-projects/{workspace_id}/?page_size=100` and `GET /workspace/list-members/{workspace_id}/?status=active&page_size=100`, together. Lists submitted deliverables in published, open plans whose reviewer (else the plan's `accept_owner`) is me and whose owner isn't, newest `submitted_at` first, like the web's `useProjectReviews`. Open goes to the project's Work tab. The person and project filters apply to it too. A plan that can't be read is skipped. |
| Approve (swipe right or button, Home included) | A sheet asks for an optional closing comment first, then `POST /task/approve-task/{task_id}/` `{ "comment" }` |
| Return (swipe left or button, then the sheet) | `POST /task/return-task/{task_id}/` `{ "note" }`. The note is the chosen reason chips plus the typed text. The API requires a note, so the button stays disabled until there is one. |

**Errors:**

- If a decision fails, the card animates back and a toast shows the error, so the decision can be tried again.
- A queue that fails to load shows an error with "Try again".

**Routing:** `approvals` is on the live router allowlist.

### Tests

[`test/modules/approvals/approvals_test.dart`](../test/modules/approvals/approvals_test.dart) covers:

- **Live queue:** the queue query, stats mapping, and the note request for one card only.
- **Live decisions:** approve and return payloads, with no refetch afterwards.
- **Failure:** a failed decision keeps the card.

### Not yet integrated

- Moving the due date when returning, and filtering on the server. The person and project filters work on the loaded queue, by name.
- The queue loads up to 100 tasks, with no paging beyond that yet.

## Projects

**Code:** [`lib/modules/projects/`](../lib/modules/projects/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/project.dart` | `ProjectItem` has health, owner, optional plan mode, progress, accepted rate and the next milestone. `ProjectMilestone` works out the working days late. |
| Repository | `data/projects_repository.dart` with `live_projects_repository.dart` | `ProjectsRepository` and `projectsRepositoryProvider`. |
| Controller | `application/projects_controller.dart` | `projectsProvider` loads the list. `create` appends the new project and refreshes New task's project picker. |
| Screen | `presentation/projects_screen.dart` with `widgets/project_card.dart` and `widgets/project_widgets.dart` | Health filter chips, expandable project cards and the New project sheet. |

**Minimal loading:**

- **List:** one request fills every card: health, owner, next milestone, progress and acceptance.
- **New project:** added to the list without a reload.
- **Plan mode:** not fetched per card. The mode tag is hidden, because only `get-plan` returns it and that call creates a plan when a project has none.

### Live mode

| Screen action | Endpoint |
|---|---|
| Project cards and filter counts | `GET /project/list-projects/{workspace_id}/?page_size=100` |
| Card figures from the plan | `GET /project/list-plans/{workspace_id}/` (an array of plans, not in the backend docs; the web uses it). Fetched alongside the list; if it fails the cards keep the project's own figures. |
| New project | `POST /project/create-project/{workspace_id}/` `{ "name" }` (the server fills in the other fields) |

**Card mapping:**

| Card element | Source |
|---|---|
| Health tag | The plan's health check, as on the project page; a closed plan shows Closed. Falls back to `health`. |
| Owner avatar | `owner` |
| Tasks done | Percent of plan tasks done; falls back to `stats.progress` |
| Accepted | Percent of deliverables accepted; falls back to `stats.first_time_right_rate` |
| Draft tag | A plan that hasn't been published |

**Promise line:** taken from `next_milestone`.

- **Late milestone:** "Next promise · {name} · {n} working days late". Working days are counted Monday to Friday.
- **On time:** "Next promise · {name} · {due}".
- **Expanded card:** shows "Promised {due}". No forecast date is shown, because the list has none.

**Errors:** a failure shows an error with "Try again", or a toast when creating. 

**Routing:** `projects` is on the live router allowlist.

### Tests

[`test/modules/projects/projects_test.dart`](../test/modules/projects/projects_test.dart) covers:

- **Lateness:** working days late skip weekends.
- **Live list:** one request maps every card field.
- **Live create:** the new project joins the list without a reload.
- **Errors:** a broken response shows an error.
- [`test/modules/projects/project_card_rules_test.dart`](../test/modules/projects/project_card_rules_test.dart): card health, accepted and draft from the plan, and roles per mode.

### Not yet integrated

- **Card buttons:** Tasks, Files and Chat open the general screens. Filtering Tasks by project (`list-tasks?project_id=`), a project's files, and its chat aren't wired yet.
- **Not on mobile yet:** milestone editing, project editing, templates and leave, and the extra create fields (team, owner, dates, visibility).
- **Project page:** see [Project detail](#project-detail).
- **Live-only gaps:** there's no "On track" filter chip (the design shows only Off track and At risk), and the plan mode tag doesn't show.
- **Paging:** the list loads up to 100 projects.

## New project

**Code:** `projects/presentation/new_project_screen.dart` with `widgets/new_project_*.dart`, `application/new_project_controller.dart` and `new_project_editing.dart`, `domain/project_templates.dart` (with the generated `domain/templates/` catalog) and `domain/project_wizard.dart`.

The wizard from the web app replaces the name-only sheet. It has five steps: Outcome (name, outcome, owner, who accepts, needed by), Template (Start blank, or the built-in templates for the workspace type), Customise (level of detail, deliverables and tasks, roles, risks, automations), People & dates (start date, a person per role) and Preview (stats, a warning if the plan runs past the needed-by date, timeline, milestones, risks). Its 28 built-in templates come from the web app: Business and most Specials get five, Family five, Individual ten and Church eight. As on the web, a customised copy starts in Simple mode.

`buildPlan` makes the same plan the web app makes. Each deliverable's tasks run one after another on working days, a deliverable starts when those it waits for finish, milestones come from the deliverables that mark one, and the needed-by date dates the last milestone. Tasks are saved with their computed start dates.

| Action | Endpoint |
| --- | --- |
| People for the pickers | `GET /workspace/list-members/{workspace_id}/?status=active` |
| Publish or save a draft | `POST /project/create-project/{workspace_id}/` (name, description, `owner_id`, `member_ids` from the approver and roles, `start_date`, `target_date`, `approval_policy: pm_alt`, a colour), then `PUT /project/update-plan/{project_id}/` with `base_version: 1` and the plan, with `draft` set for Save draft |

After creating, the app opens the new project.

**Not yet integrated:** "My templates" (`save-template`, `delete-template`) and saved wizard drafts (`save-draft`, `delete-draft`). The web uses them; the backend docs don't describe them.

## Project detail

**Code:** `lib/modules/projects/` — `domain/project_plan.dart`, `domain/project_rules.dart`, `data/project_detail_repository.dart` with `live_project_detail_repository.dart`, `application/project_detail_controller.dart`, and `presentation/project_detail_screen.dart` with its widgets.

**Open project** on an expanded project card opens the page in Simple mode, the mode every plan starts in:

- **Overview:** outcome and brief, accepted delivery (separate from tasks done), next milestone with its forecast, needs attention, milestones, deliverables, health (schedule, cost, quality) with a "Why?" sheet, priority actions and activity.
- **Work:** plan tasks grouped by deliverable, filtered by All, Today, Upcoming, Waiting and Done. A task opens its task page when it is also a workspace task.
- **Dates:** milestones and task finish dates by month.
- **Files:** evidence attached to deliverables, and a link to Files.
- **Sheets:** review a deliverable (accept or return with a reason), submit or re-submit for review, add evidence, add a deliverable, and close or reopen the project with a lesson or reason.

`project_rules.dart` works out forecasts (the last task finish of a milestone's deliverables, in Monday-to-Friday working days), lateness, health and priority actions, and applies each change with a history and activity line. Health follows the web rule: schedule is amber 1–5 working days late and red after that, and the worst dimension wins.

### Live mode

| Screen action | Endpoint |
|---|---|
| Project, people and health | `GET /project/get-project/{project_id}/` |
| Plan | `GET /project/get-plan/{project_id}/` (the server creates a Simple plan when there is none) |
| Every change | `PUT /project/update-plan/{project_id}/` `{ "base_version", "plan" }` |
| Submit, accept, return, add evidence | `POST /project/deliverable-action/{project_id}/{deliverable_id}/` `{ "base_version", "action": "submit" \| "accept" \| "return" \| "evidence", "reason"?, "name"? }`. Not in the backend docs; the web uses it so a reviewer who can't edit the plan can still decide. |
| Open a plan task | The plan row's `task_id`; older rows without one are found with `GET /task/list-tasks/{workspace_id}/?scope=all&project_id=…&search=…` by title and assignee. |

- **Whole-plan saves:** the repository keeps the last plan it read and writes back only what the app changes: deliverable state, version, acceptance, return reason, evidence and history, new tasks and milestones, activity, and closing. Risks, budget, baselines and the other Intermediate and Advanced fields are sent back unchanged.
- **Conflicts:** a stale `base_version` returns 409. The page reloads the plan and asks the person to try again.
- **Permissions:** the project owner, alternate owner and members with the `project_manager` role can add deliverables and close the project. Reviewers accept or return, and owners submit. As on the web, a project manager or workspace admin can review in the reviewer's place, but nobody reviews their own deliverable.
- **Routing:** `project` is on the live router allowlist.

### Intermediate and Advanced modes

The ⋯ menu's **Change mode** switches a project between Simple, Intermediate and Advanced (owners and alternate owners). The tabs follow the web app:

- **Intermediate:** Overview, Work, **Plan** (timeline bars per task with the critical task outlined, Approve baseline, Compare with a baseline, a delay-ripple preview and the dependency list), **People** (workload by week from task effort on a 40-hour week, capacity conflicts with who has room and Request a swap, and members), **Money** (budget, actual, outstanding commitments, remaining estimate, forecast, available, exposure, entries, and adding an expense or commitment) and **Reports** (the weekly promise report, milestones against baseline v1, and saved snapshots).
- **Advanced:** **Command centre** (exceptions with a shortcut to the right tab, the decision clock and the promise map), **Delivery** (work plus the plan), **Resources** (people), **Commercials** (money plus revenue, margin and earned value: PV, EV, AC, SPI, CPI, CV, SV, EAC), **Governance** (stage gates with approve, approve with conditions or reject, decisions, risks and issues, scope changes, and the outcome ledger) and **Analytics** (the rescue studio comparing keep plan, add capacity and reduce scope, with Commit saving a new baseline, plus earned value).

The figures live in `domain/controls_rules.dart` and `domain/rescue_rules.dart`, and each change is a step in `domain/controls_workflow.dart` with an activity line. Live mode reads `budget`, `cost_baseline`, `baselines`, `risks`, `changes`, `gates`, `decisions`, `benefits` and `snapshots` from the plan, along with task `effort`, `deps` and `blocker` and deliverable `budget`. A save writes back only the lists that changed, laid over the server's rows by id, plus `mode` and task start, duration and state.

### Members

**Code:** `domain/project_members.dart`, `data/project_members_repository.dart` (with its live part), `application/project_members_controller.dart`, and `presentation/widgets/project_members.dart` with `project_member_sheet.dart`. Email invites and deleting use `data/project_access_repository.dart` (live part `live_project_access.dart`), `application/project_access_controller.dart` and `presentation/widgets/project_invites.dart`.

The People tab (Resources in Advanced, and now in Simple mode too) starts with the Members card from the web app's Members tab. It lists each member with their role (PM, alternate PM or member) and their assigned, done and on-time numbers. The PM, the alternate PM and workspace owners and admins can add people and remove members. The PM and alternate PM can't be removed.

| Action | Endpoint |
| --- | --- |
| Members, roles and task numbers | `GET /project/get-project/{project_id}/` (`members`, `owner`, `alternate_owner`) |
| Who can be added | `GET /workspace/list-members/{workspace_id}/?status=active&page_size=100`, minus current members |
| Add | `POST /project/add-member/{project_id}/` `{ "user_id" }`. A `409` (already a member) shows "already on this project". |
| Change role | `PUT /project/update-member/{project_id}/{membership_id}/` `{ "role" }` (not in the backend docs). Roles follow the mode: Simple has project manager, member and viewer; Intermediate adds reviewer and team lead; Advanced adds sponsor and finance. |
| Remove | `DELETE /project/remove-member/{project_id}/{membership_id}/`. A `409` (open tasks) puts the member back and asks for their tasks to be reassigned. |

Each change reloads the plan, so new members show up in its people pickers.

**Invited by email** sits under the members for whoever can manage the project. It lists open invitations with their role and expiry, and offers Invite by email, Send again and Cancel. Invites, resends and cancels aren't in the backend docs; the web uses them.

| Action | Endpoint |
| --- | --- |
| Open invitations | `GET /project/get-project/{project_id}/` (`invites[]`: `id`, `email`, `role`, `expires_at`) |
| Invite by email (an email and a role from the mode's list, without project manager) | `POST /project/invite-to-project/{project_id}/` `{ "email", "role" }`. The toast offers Copy link with the answer's `invite_url`. |
| Send again | `POST /project/resend-project-invite/{project_id}/{invite_id}/`, with Copy link for the fresh link |
| Cancel (leaves the list at once and comes back if refused) | `DELETE /project/cancel-project-invite/{project_id}/{invite_id}/` |

**Delete project** is in the ⋯ menu for the PM and workspace owners and admins. After a confirm it sends `DELETE /project/delete-project/{project_id}/`, refreshes the project list and leaves the page.

**Project card:** Tasks, Files and People open the project on the tab that holds them (`openedProjectProvider` takes a `ProjectSection`). Tasks opens Work (Delivery in Advanced). Files opens Files, now a tab in every mode. People opens People (Resources in Advanced). People replaced the Chat button, because projects have no chat.

### Tests

- `test/modules/projects/project_members_test.dart`: live roles, stats and candidates, the add and remove requests, and a refused removal rolling back. The card buttons and the add sheet are covered in `test/widget_test.dart`.
- `test/modules/projects/project_access_test.dart`: the invites list, the email check, invite, resend and cancel bodies, a refused cancel coming back, and delete-project.

[`test/modules/projects/project_detail_test.dart`](../test/modules/projects/project_detail_test.dart) and [`project_controls_test.dart`](../test/modules/projects/project_controls_test.dart) cover working days, forecasts and health, money and earned value, capacity conflicts, delay ripple, rescue options, governance steps, the review queue, submit/return/resubmit/accept versions, the live load and a save that keeps unknown plan fields, and the 409 conflict.

### Not yet integrated

- **Modes:** publishing a draft plan, gate evidence and conditions editing, benefit measurements, budget overrides, capacity bookings and automations.
- **Evidence:** "Add photo or file" records the file name on the deliverable. The file itself isn't uploaded to the file library yet.
- **Tasks:** plan task state changes, blockers, checklists and comments are read-only on mobile.
- **Closing:** the authorised exception and follow-up fields.
- **Notifications (server):** submitting, accepting or returning a deliverable sends no notification yet, so reviewers and owners only see changes on the project page.
- **Web-only plan calls:** `update-plan-task` (a task owner editing their own row without a whole-plan save), `run-automations`, and `upload-file` for evidence.
- **Answering an invitation:** `respond-invite` and `accept-invite-public` work from the emailed link on the web; the app has no deep link for it.

## Teams

**Code:** [`lib/modules/teams/`](../lib/modules/teams/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/team.dart` | `TeamItem` (list card), `TeamDetail` (members, lanes, `TeamStats`), `TeamMember` (lead flag, open tasks, membership and lane), `TeamRoutine`, `TeamFile` and `TeamDirectory`. |
| Repository | `data/teams_repository.dart` with `live_teams_repository.dart` | `TeamsRepository` and `teamsRepositoryProvider`. |
| Team settings | `data/team_admin_repository.dart` with `live_team_admin.dart` | `teamAdminRepositoryProvider`: update, delete, set lead, add and remove members, create a lane. |
| Providers | `application/teams_controller.dart` | `teamsProvider`, `openedTeamProvider`, `teamDetailProvider(id)` (moving someone to a lane shows at once and goes back on failure; `edit`, `setLead`, `addMembers`, `removeMember`, `createLane` and `delete` save, then reload the team and the list), `teamCanManageProvider(id)`, and `teamTasksProvider`, `teamRoutinesProvider` and `teamFilesProvider`. |
| Screens | `presentation/teams_screen.dart` (list cards) and `team_detail_screen.dart` with `widgets/team_lanes.dart`, `team_tabs.dart` and `team_ui.dart` | The list opens the team page. The page has a header (lead, member count, description, avatars), members grouped by lane with their workload, and Tasks, Routines, Metrics and Files tabs. |

### Live mode

| Screen action | Endpoint |
|---|---|
| Team cards | `GET /team/list-teams/{workspace_id}/?page_size=100` (`stats.weekly_progress`, `member_preview`) |
| Team page | `GET /team/get-team/{team_id}/` (members with `role`, `in_progress_tasks` and `lane`, `lanes`, `stats`) |
| New team (owner or admin; **+** on the list) | `POST /team/create-team/{workspace_id}/` `{ "name", "lead_id"?, "member_ids", "lanes" }`, then the list reloads and the new team's page opens |
| Move someone to a lane (lead, owner or admin) | `PATCH /team/set-member-lane/{team_id}/{membership_id}/` `{ "lane_id" }`; `null` for none |
| Tasks tab | `GET /task/list-tasks/{workspace_id}/?scope=all&team_id=…&status=not_started&status=in_progress&status=submitted&status=returned&sort_by=due` |
| Routines tab | `GET /routine/list-routines/{workspace_id}/?team_id=…` (`completion_rate`, `active`) |
| Files tab | `GET /file/list-files/{workspace_id}/?team_id=…`; tapping a file opens its task |
| Message a member | `ChatRepository.start` → `POST /chat/start-dm/{workspace_id}/` |
| ⋯ › Edit team (lead, owner or admin): name and description | `PUT /team/update-team/{team_id}/` `{ "name", "description" }`; a blank description sends `null` |
| ⋯ › Manage people: add (one request a person) and remove (not the lead) | `POST /team/add-member/{team_id}/` `{ "user_id" }`, `DELETE /team/remove-member/{team_id}/{membership_id}/` |
| ⋯ › New lane | `POST /team/create-lane/{team_id}/` `{ "name" }` |
| ⋯ › Change lead (owner or admin) | `PATCH /team/set-lead/{team_id}/` `{ "user_id" }` |
| ⋯ › Delete team (owner or admin; asks first, then leaves the page) | `DELETE /team/delete-team/{team_id}/`. A `409` (open tasks) shows its message. |

- **New team:** the sheet follows the web's dialog: a name (required), a lead (defaults to me), members, and lanes typed one at a time (Enter adds one; repeats are dropped). The lead and members come from the workspace's active members in a searchable `TmsMemberPicker`.
- **More:** live Specials now get their own More tools (before, they fell back to Business's). Specials label Projects, Teams and Attendance in their own words (Performance keeps its name on More, as in the web sidebar; its page title still uses the workspace's word), and the admin group uses their Users title (Exco & roles for alumni). Live mode hides any section the backend doesn't serve.
- **Titles:** non-Business workspaces use the web's `space:vocab` words. Alumni, for example, shows Alumni & committees, Events & projects, Volunteer activity and Meeting attendance (see `workspaces.vocab` in `en.json` and `workspace_vocab.dart`).
- **Workload:** green up to 1 task in progress, amber at 2, red at 3 or more, as on the web.
- **Who manages:** workspace owners and admins, and the team lead.
- **Routing:** `teams` and `team` are on the live router allowlist.

### Tests

[`teams_test.dart`](../test/modules/teams/teams_test.dart) and [`team_detail_test.dart`](../test/modules/teams/team_detail_test.dart) cover the list, New team validation, the live `create-team` body, the live `get-team` mapping, lane saves with rollback, the tab queries, and each team settings request with the reload after it. A widget test in `test/widget_test.dart` opens a team, moves a member to another lane and switches tabs. [`alumni_people_flow_test.dart`](../test/modules/teams/alumni_people_flow_test.dart) checks the alumni page titles against Business, runs New team (name check, a lane, the new team's page), and runs Exco & roles' Edit details (first-name check, clearing the manager, the Unmapped count).

### Not yet integrated

- **Job titles:** `get-team` doesn't include them, so live member cards show names only. The web reads them from the people list.
- **Team settings:** the colour, and renaming, reordering or deleting lanes.
- **Paging:** teams, members and each tab load up to 100 items.

## Attendance

**Code:** [`lib/modules/attendance/`](../lib/modules/attendance/). It uses `lib/core/services/location_service.dart` for the device position.

| Layer | File | Role |
|---|---|---|
| Models | `domain/attendance.dart` | `DayStatus`, `AttendanceToday` (status, record, place, schedule window, holiday), `AttendanceRecord`, `AttendanceStats`, `BoardEntry`, `Weather`, and `AttendanceRefused`, which carries the server's reason. |
| Repository | `data/attendance_repository.dart` with `live_attendance_repository.dart` | `AttendanceRepository` and `attendanceRepositoryProvider`. |
| Controllers | `application/attendance_controller.dart` | `attendanceTodayProvider` (clock in and out), `attendanceMonthProvider`, `attendanceHistoryProvider`, `attendanceBoardProvider` and `attendanceWeatherProvider`. |
| Settings | `domain/attendance_settings.dart`, `data/attendance_settings_repository.dart` , `application/attendance_settings_controller.dart` | `AttendanceSettings` wraps the server's settings document. Edits are made to a copy, so fields the app doesn't show are kept. `attendanceSettingsProvider` loads and saves it, and `attendanceSettingsError` repeats the server's 422 checks. |
| Screen | `presentation/attendance_screen.dart` with `widgets/attendance_clock.dart`, `attendance_widgets.dart`, `attendance_lists.dart`, `attendance_settings_tab.dart` and `attendance_settings_lists.dart` | Today, History and Team tabs, plus Settings for owners and admins. |

**Location:**

- `LocationService` (package `geolocator`) asks for when-in-use permission at clock-in and waits up to 12 seconds for a fix.
- If location is off or refused, it sends `lat`/`lng` as `null`. The server then decides, and only refuses when the workspace has a location check.
- The location permissions are declared in `AndroidManifest.xml` (fine and coarse) and in `Info.plist` (`NSLocationWhenInUseUsageDescription`).

**Minimal loading:**

- **Today tab:** loads today and the month, plus the weather when the workplace has a location.
- **History and Team:** each loads only when its tab is opened.
- **Clock in or out:** today is replaced with the server's response. The month, history and board refresh in the background.

### Live mode

| Screen action | Endpoint |
|---|---|
| Today card (status, record, place, holiday, arrival window) | `GET /attendance/get-today/{workspace_id}/` |
| Weather tag | `GET /attendance/get-weather/{workspace_id}/?lat=&lng=` using the first location's centre. Hidden when there's no location or the provider is unavailable (503). |
| Clock in / out | `POST /attendance/clock-in/…` / `clock-out/…` `{ "lat", "lng", "accuracy_m" }` |
| Your month (punctuality ring, counts, calendar, usual arrival/leaving, time logged, late arrivals of limit) | `GET /attendance/get-stats/{workspace_id}/?period=month` |
| History | `GET /attendance/list-records/{workspace_id}/?page_size=30`, plus the month's absent days from `get-stats` |
| Team | `GET /attendance/list-board/{workspace_id}/` (a plain array) |
| Settings tab | `GET /attendance/get-settings/{workspace_id}/` |
| Save settings | `PUT /attendance/update-settings/{workspace_id}/` with the whole document. `exempt` is sent as `exempt_ids`, and `can_edit` is left out. Saving refreshes today and the month. |

**Settings:** the tab covers tracking on or off, the location and Wi-Fi checks (and requiring both), fixed or flexible hours with their windows, grace period, earliest clock-in, the absence cut-off, working days, lateness alerts (limit, period, tell the line manager), office locations (add one at the device's position with a radius, edit its name, address or radius, move it to where you stand, or remove it), office networks (IPv4, IPv6 or CIDR ranges), exempt people, and who else hears about lateness (`notify_ids`). It also covers and observing public holidays or adding workspace days off. When `can_edit` is false, the tab is read-only. A 403 or 422 on save shows the server's `detail`.

**Refusals:** a 403 or 409 on clock-in or clock-out throws `AttendanceRefused` with the server's `detail`. The toast shows it word for word, as the integration guide says (for example "You're 1.2 km from Head office…"). Other failures show the translated network error.

**Routing:** `attendance` is on the live router allowlist.

### Tests

[`test/modules/attendance/attendance_test.dart`](../test/modules/attendance/attendance_test.dart) covers:

- **Live mapping:** today, weather, stats, history and board responses.
- **Clock-in:** sends the device position.
- **Refusals:** a refusal surfaces the server's sentence.
- **Weather:** hidden when unavailable.

[`test/modules/attendance/attendance_settings_test.dart`](../test/modules/attendance/attendance_settings_test.dart) covers:

- **Document edits:** edits copy the document and keep unknown fields.
- **Save body:** the PUT body uses `exempt_ids`.
- **Validation:** the checks match the server's.
- **Settings edits:** adding and editing offices, exemptions and lateness contacts.
- **Network entries:** IPv4, IPv6 and CIDR entries are accepted.
- **Live routes:** load and save use the documented routes.
- **Refusals:** a 422 surfaces the server's sentence.

### Not yet integrated

- **Settings:**
  - Drawing or redrawing polygon areas, which needs a map. Areas drawn on the web keep their shape, and their name and address can still be edited.
  - The country and the time zone.
- **Not in the mobile design:** the clock-in note, history filters and CSV export, and picking another person or date on the board.
- **Time zone:** times are shown in the device's time zone. The guide says to use the workspace time zone when it differs.
- **Clock-in message (server):** in the 8 Dec test the server answered a clock-in that carried `lat`/`lng` with its Wi-Fi message. The app shows the server's message as is.
- **Board polling:** the board doesn't poll (the guide suggests every 30 s); it refreshes when the tab is reopened or after clocking.
- **Paging:** History loads the latest 30 records.

## Reports & Performance

**Code:** [`lib/modules/reports/`](../lib/modules/reports/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/report.dart` | `DailyReport`, `ReportField` (whose `role` matches done, plan or blockers from the label, as the server does), `TeamReports`/`TeamReport`, `ReportPeriod`, `Performance`/`PerfMetric`. |
| Repository | `data/reports_repository.dart` with `live_reports_repository.dart` | `ReportsRepository` and `reportsRepositoryProvider`. |
| Controllers | `application/reports_controller.dart` | `dailyReportProvider` (send), `teamReportsProvider` and `performanceProvider((team, period))`. |
| Screens | `presentation/reports_screen.dart` (`widgets/report_form.dart`, `team_summaries.dart`) and `performance_screen.dart` (`widgets/performance_widgets.dart`, `performance_charts.dart`) | Reports (Log today, Team summaries) and Performance (Me, My team). |

**Report form:**

- **Layout:** the routine's fields fill the design's slots. "Done" fields come first, then "next/plan" with the "Tomorrow's focus" hint. The "blockers" field sits behind the "I'm blocked" toggle, and any other field follows.
- **Field types:** choice and rating fields use chips.
- **Send:** stays disabled until every required field shown has an answer.

**Minimal loading:**

- **Log today:** `list-my-routines` finds today's report, then a single `get-routine` loads its questions. Sending marks the report sent locally, with no reload.
- **Team summaries:** load only when that tab is opened.
- **Performance:** one overview call per scope and period, cached while the screen is open.

### Live mode

| Screen action | Endpoint |
|---|---|
| Log today | `GET /routine/list-my-routines/{workspace_id}/` (the first `report` routine: title, `due_time`, current occurrence, `can_log`, whether it's logged), then `GET /routine/get-routine/{routine_id}/` for its fields |
| Send report | `POST /routine/submit-log/{routine_id}/` `{ "occurrence_date", "answers" }` (keyed by field id; number and rating are sent as numbers) |
| Team summaries | `GET /routine/team-status/{workspace_id}/?occurrence_date=today` (names, sent, late and the "N of M sent" header) and `GET /routine/list-summaries/{workspace_id}/?days=1` (done and blockers), joined by user id |
| Performance | `GET /report/get-overview/{workspace_id}/?scope=me\|team&preset=This Week\|This Month\|Last Month\|This Quarter` |

**Performance mapping:**

| Screen element | Source |
|---|---|
| Period range | `period` |
| Me tab cards | `completed`, `on_time_rate`, `recurring_compliance` (Recurring compliance, as on the web), `first_time_right_rate` |
| My team tab cards | `completed`, `on_time_rate`, `first_time_right_rate`, `average_rounds` |
| Card caption | `delta` (▲/▼, "pts" for percentages). Fewer rework rounds counts as better. |
| Thermometer | `saved_days` |
| Bars | `weekly` |
| Needs attention | `attention` |

**Routing:** `reports` and `performance` are on the live router allowlist.

**Export for appraisal** (the Performance header's download icon and the button under the figures) sends `GET /report/export-appraisal/{workspace_id}/?preset={period}` through `authorizedDownloadProvider`, then saves `appraisal-{date}.csv` with `MediaService.saveDocument` (`data/appraisal_export_repository.dart`, `exportAppraisalProvider`). Tested in `test/modules/reports/appraisal_export_test.dart`.

### Tests

[`test/modules/reports/reports_test.dart`](../test/modules/reports/reports_test.dart) covers:

- **Field roles:** matched from the label.
- **Live report:** the routine and its fields load in two requests, and submit-log sends the answers.
- **Live team:** status and summaries join correctly.
- **Live performance:** the overview query and mapping.

### Not yet integrated

- **Me tab:** the design's "on-time streak" and "punctuality" aren't overview metrics. Live shows the overview's own metrics instead; punctuality is in Attendance.
- **Team cards:** there's no per-person "N% this month · streak" line in live (it would need `get-person` for each person).
- **Not in the mobile design:** reviewing or reacting to reports (`review-log`, `react-summary`), a routine's log history (`list-logs`, `get-log`), the logs CSV (`export-logs`), catch-up days and attachments.
- **Appraisal export:** the CSV only; the web's PDF comes from its print dialog.
- **One report form:** a live report that can be logged shows Home's form on the Reports tab too (`ReportLogPanel`): one input per routine question, blockers included, with images and attachments. Reports outside their window use the tab's own form, with the same questions and no "I'm blocked" switch or project chips.
- **Recurring compliance:** the card shows `recurring_compliance`, on-time logs out of logs submitted, under the web's name. Missed days don't lower it.

## Files

**Code:** [`lib/modules/files/`](../lib/modules/files/). It uses `MediaService.pickFiles` for picking files and `TasksRepository.byId` to open a file's task.

| Layer | File | Role |
|---|---|---|
| Models | `domain/file_item.dart` | `FileItem` (name, kind, size, uploader, task, project, date, download URL), `FileKind` and `PickedFile`. |
| Repository | `data/files_repository.dart` with `live_files_repository.dart` | `FilesRepository`, `filesRepositoryProvider` and `fileKindOf`. |
| Controller | `application/files_controller.dart` | `filesProvider` loads the library. `upload` adds the new files at the top. |
| Screen | `presentation/files_screen.dart` with `widgets/file_list_widgets.dart` | Type chips, the project and owner chips, file rows and upload. |

**Minimal loading:**

- **Library:** one request fills the list.
- **Filters:** the type, project and owner chips filter the loaded files. The project and owner choices come from those files.
- **Uploads:** join the list without a reload.
- **Opening a task:** the file row only knows the task's id, title and reference. That isn't enough for an accurate detail screen, so tapping a row calls `get-task` once, then opens the task.

### Live mode

| Screen action | Endpoint |
|---|---|
| File list | `GET /file/list-files/{workspace_id}/?page_size=100` |
| Upload (Photos or Browse, then choose one of my open tasks) | `POST /file/upload-file/{workspace_id}/` (multipart `task_id` and `file`, one request per file) |
| Tap a file | `GET /task/get-task/{task_id}/`, then the task detail |

**Row mapping:**

| Row element | Source |
|---|---|
| Badge | the extension; colour by `kind` |
| Subtitle | task title |
| Details line | `uploaded_by.first_name` · `created_at` · `file_size` |
| Project filter | `project` (or `team`) |

**Routing:** `files` is on the live router allowlist.

### Tests

[`test/modules/files/files_test.dart`](../test/modules/files/files_test.dart) covers:

- **Kinds:** a file's kind from its name.
- **Live list:** one request maps every row field.
- **Live upload:** sends multipart with the task id and file name.
- **Tapped file:** loads its task by id.

### Not yet integrated

- **Download:** the download icon is decorative. Opening or saving `download_url` needs the download flow in `download_integration.md` and a save or open service.
- **Server-side filters:** filters run on the client; `kind`, `project_id` and `uploader_id` filtering and search aren't used.
- **Not in the mobile design:** file stats, inline image uploads (`/file/upload/`), and the upload policy check.
- **Paging:** the list loads up to 100 files.

## Journal

**Code:** [`lib/modules/journal/`](../lib/modules/journal/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/note.dart` | `JournalNote`, `NoteDraft`, `JournalShelf` (`active`, `archived`, `trashed`) and `noteColors`, which lists the design's six colours by API name. |
| Repository | `data/journal_repository.dart` with `live_journal_repository.dart` | `JournalRepository` and `journalRepositoryProvider`. |
| Controller | `application/journal_controller.dart` | `journalProvider` loads my notes; `create`, `edit`, `togglePin`, `snooze`, `archive`, `trash`, `restore`, `deleteForever` and `emptyTrash` change them. `journalShelfProvider((shelf, search))` loads the Archive and Trash tabs and search results. The list stays pinned first, then most recently changed, as the server orders it. |
| Screen | `presentation/journal_screen.dart` | Filter chips (counted for the first four), masonry note cards, pinning, the compose sheet that also edits a tapped note, the search box, and each note's ⋯ menu (also on long-press) in `journal_note_actions.dart`, with the Trash tab's Empty trash. |

**Minimal loading:**

- **List:** one request loads the notes.
- **Filters:** All, Pinned, Reminders and Recent (changed in the last 7 days) filter the loaded notes.
- **Create and pin:** each replaces or adds the server's copy, with no reload.

### Live mode

| Screen action | Endpoint |
|---|---|
| Notes | `GET /note/list-notes/{workspace_id}/?state=active&page_size=100` |
| Save note | `POST /note/create-note/{workspace_id}/` `{ "title", "body", "color", "remind_at"? }` |
| Pin / unpin | `POST /note/pin-note/{note_id}/` `{ "pinned" }` |
| Edit note | `PATCH /note/update-note/{note_id}/` `{ "title", "body", "color" }`, then `PUT /note/set-reminder/{note_id}/` `{ "remind_at" }` or `DELETE /note/clear-reminder/{note_id}/` when the reminder changed |
| Archive and Trash tabs | `GET /note/list-notes/{workspace_id}/?state=archived` or `state=trashed`, `page_size=100` |
| Search box (the header's search icon) | `GET /note/list-notes/{workspace_id}/?state={tab's shelf}&search={q}&page_size=100`; the first four tabs still filter the results |
| ⋯ › Archive, or Move back to notes | `POST /note/archive-note/{note_id}/` `{ "archived": true }` or `{ "archived": false }`. Archiving unpins on the server. |
| ⋯ › Move to trash | `POST /note/trash-note/{note_id}/` |
| ⋯ › Restore (Trash tab; tapping a trashed note opens this menu) | `POST /note/restore-note/{note_id}/` |
| ⋯ › Delete for good (asks first) | `DELETE /note/delete-note/{note_id}/` |
| Empty trash (asks first) | `POST /note/empty-trash/{workspace_id}/` |
| ⋯ › Snooze 15 minutes, 1 hour or until tomorrow (a reminder that has rung) | `POST /note/snooze-reminder/{note_id}/` `{ "snooze_minutes": 15 \| 60 \| 1440 }` |

- **Colours:** the six design colours map to `violet`, `lime`, `rose`, `sky`, `amber` and `slate`. The API's `teal` shows as `slate`.
- **Reminders:**
  - "Remind me" sends `remind_at` for 9:00 on the chosen day, or an hour from now if that time has passed, since the server needs a future time.
  - Reminders with `reminder_state: done` don't show.
- **Routing:** `journal` is on the live router allowlist.

### Tests

[`test/modules/journal/journal_test.dart`](../test/modules/journal/journal_test.dart) covers:

- **Live list:** the list query and the colour and reminder mapping.
- **Live create:** the payload, with `remind_at` in UTC.
- **Live pin:** replaces the note in the list.
- **Edit:** sends the PATCH and clears a removed reminder.
- **Shelves:** the shelf and search query, and the archive, trash, restore, snooze, empty-trash and delete requests.

[`test/modules/journal/journal_shelves_test.dart`](../test/modules/journal/journal_shelves_test.dart) archives and trashes notes from the menu, moves one back, empties the trash and searches.

### Not yet integrated

- **Summary counts** (`get-summary`): the Archive and Trash tabs show no count.
- **The reminder alarm:** `list-due-reminders` polling and the alarm sound (`ring`/`voice`). Snooze is offered from the note menu once a reminder has rung, and Calendar's reminder sheet dismisses or clears.
- **Paging:** the list loads up to 100 notes.

## Calendar

**Code:** [`lib/modules/calendar/`](../lib/modules/calendar/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/calendar_item.dart` | `CalendarItem` (one dated row from any feature), `CalendarKind`, `Meeting` with each person's `MeetingResponse`, a suggested time (`MeetingProposal`) and `MeetingDraft`. |
| Repository | `data/meetings_repository.dart` with `live_meetings_repository.dart` | `MeetingsRepository` and `meetingsRepositoryProvider`. The live calendar reads its aggregate through `data/calendar_reads.dart`. |
| Controllers | `application/calendar_controller.dart`, `application/calendar_people.dart` | `meetingsProvider` books, answers, suggests a time, takes or keeps a suggestion and cancels. `calendarItemsProvider` merges meetings, journal reminders, my tasks, reviews, my routine due dates, birthdays, project milestones (Business), my clock-ins, and holidays. Holidays come from the attendance month's holiday days, plus Nigeria's fixed-date public holidays for this year and next. `freeSlots` finds open times. `calendarPeopleProvider` gives me and the people I can book. |
| Screen | `presentation/calendar_screen.dart` and its widgets | Month and week views with kind dots, kind filter chips, the day agenda, meeting requests, the meeting and reminder sheets, Book a meeting and Add a reminder. |

### Live mode

The month and week grids read the personal workspace feed from `GET /calendar/get-feed/{workspace_id}/`. The request covers the six-week grid. Rows are grouped by the server’s workspace-local date. Completed records, project deadlines and observed holidays come from the feed.

The request banner uses `list-meetings`. Meeting details use `get-meeting` and the caller-specific response, proposal and cancellation permissions. Booking uses member IDs, the first invitee’s attendance availability and UTC timestamps. Booking from a conversation includes its ID. Meeting actions use `create-meeting`, `respond-meeting`, `resolve-proposal` and `cancel-meeting`. The feed refreshes after writes and on a 30-second timer. A calendar notification opens the referenced meeting.

Reminder creation, editing, clearing and dismissal use the Journal API. The calendar fetches an individual note by ID before opening its reminder sheet.

### Verification and remaining work

Calendar tests cover live meeting payloads, availability, workspace date bucketing, routine kinds and milestone project references. The business route smoke test opens the booking and visitor invitation sheets.

A project or milestone row opens its project from `ref_id` (a milestone's `ref_id` is its project, and its subtitle is the project name). A routine row reads its kind from `status` (`report` opens Reports and `task` opens Tasks).

Still open: routine occurrences, birthdays and attendance records open their feature landing screens, not the specific occurrence, wish card or attendance record. The availability picker also renders busy intervals, using the label only when the server supplies it.

## Workspace admin

**Code:** [`lib/modules/admin/`](../lib/modules/admin/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/admin.dart` | `WorkspaceMember` (members and pending invites), `MemberRole`, `MemberStatus`, `MemberInvite`, `Routine` with `RoutineField`s, `RoutineLogs` and `WorkspaceSettings`. |
| Repository | `data/admin_repository.dart` with `live_admin_repository.dart` and `live_routines.dart` | `AdminRepository` and `adminRepositoryProvider`. |
| Onboarding | `data/live_onboarding.dart`, `application/onboarding_controller.dart` | `joinRequestsProvider` (approve or reject), `signupLinkProvider` (on or off, regenerate) and `bulkInvitesProvider` (several emails, a CSV upload and the CSV template). |
| Controllers | `application/admin_controller.dart` | `workspaceRoleProvider`, `canManageWorkspaceProvider`, `membersProvider`, `routinesProvider`, `routineLogsProvider`, `routineTargetsProvider` and `workspaceSettingsProvider`, plus `inviteError` and `routineError` validation. |
| Screens | `presentation/members_screen.dart`, `routines_screen.dart`, `workspace_settings_screen.dart`, `approval_types_screen.dart` | Members & roles (titled Users, Planners & roles, Workers & roles or Exco & roles by workspace), the invite and member sheets, routines with the editor and Who logged grid, workspace settings, and the built-in approval rules and role permissions. |

**Workspace settings** also works as a hub, like the web's settings tabs. It links to:

- the members page, and the Joining sheet (signup link, plus the requests waiting);
- Attendance, which opens on its Settings tab;
- Visitor setup and Self check-in;
- Routines;
- the organogram and Approval types (both Business only).

More shows a **Workspace** group to owners and admins: Members & roles (not in Individual), Manage routines, Approval types (Business only) and Workspace settings.

### Live mode

| Screen action | Endpoint |
|---|---|
| My role (shows the Workspace group) | `GET /workspace/my-role/{workspace_id}/` |
| Members | `GET /workspace/list-members/{workspace_id}/?page_size=100`, then `GET /people/list-people/{workspace_id}/?page_size=100` for each member's job title, phone, location, `team` and `reports_to` (skipped if it fails), then `GET /workspace/list-invites/{workspace_id}/` (skipped when not allowed) |
| Edit details (owner or admin) | `PUT /people/update-person/{workspace_id}/{user_id}/` `{ "first_name", "last_name", "job_title", "phone", "location", "team_id", "reports_to_id" }`; `null` clears phone, location, team or manager. The work email can't change. |
| Unmapped filter | Active members who aren't admins and have no `reports_to`, worked out on the device (the web's rule) |
| Invite | `POST /workspace/invite-member/{workspace_id}/` `{ "email", "role", "first_name"?, "last_name"?, "job_title"? }` |
| Admin access | `PATCH /workspace/update-member-role/{workspace_id}/{membership_id}/` `{ "role" }`, or `PATCH /workspace/update-invite/…` for an invite |
| Deactivate / reactivate | `PATCH /workspace/update-member-status/{workspace_id}/{membership_id}/` `{ "status": "suspended" \| "active" }` |
| Remove / cancel invite | `DELETE /workspace/remove-member/…` or `DELETE /workspace/cancel-invite/…` |
| Resend invite | `POST /workspace/resend-invite/{workspace_id}/{invite_id}/` |
| Copy invite link (a pending invite's sheet) | `GET /workspace/get-invite-link/{workspace_id}/{invite_id}/` (`invite_url`), copied to the clipboard. An expired invite answers `400`; resend it. |
| Export people (download icon in the People header) | `GET /people/export-people/{workspace_id}/` through `authorizedDownloadProvider`, saved as `people.csv` with `MediaService.saveDocument` (`data/people_admin_repository.dart`; tested in `test/modules/admin/people_admin_test.dart`) |
| Routines | `GET /routine/list-routines/{workspace_id}/?active=true` and `?active=false` |
| Save routine | `POST /routine/create-routine/{workspace_id}/` or `PUT /routine/update-routine/{routine_id}/`, with the questions as `fields` |
| Pause / resume | `PUT /routine/update-routine/{routine_id}/` `{ "active" }` |
| Delete routine | `DELETE /routine/delete-routine/{routine_id}/` |
| Who logged | `GET /routine/logs-grid/{routine_id}/` |
| Routine teams and people | `GET /team/list-teams/{workspace_id}/`, `GET /workspace/list-members/{workspace_id}/?status=active` |
| Settings | `GET /workspace/get-workspace/{workspace_id}/`, `PUT /workspace/update-settings/{workspace_id}/` |
| Rename | `PUT /workspace/update-workspace/{workspace_id}/` `{ "name" }`, then the account's workspace list reloads |
| Logo | `POST /workspace/set-logo/{workspace_id}/` as multipart `file`. PNG, JPEG, GIF, WEBP, BMP or TIFF are checked before upload; SVG is refused. |
| Organogram (Business) | `GET /people/get-organogram/{workspace_id}/` |
| Join requests (Members › Requests, managers only) | `GET /people/list-people/{workspace_id}/?status=pending`, keeping `is_signup_request` rows |
| Approve / reject a join request | `POST /workspace/approve-signup/{workspace_id}/{membership_id}/` or `…/reject-signup/…` |
| Signup link | `GET /workspace/get-signup-link/{workspace_id}/`, `PUT /workspace/update-signup-settings/{workspace_id}/` `{ "enabled" }`, `POST /workspace/regenerate-signup-link/{workspace_id}/` |
| Invite several | `POST /people/bulk-invite/{workspace_id}/` `{ "items": [{ "email", "role", … }] }` |
| CSV upload | `POST /people/bulk-upload/{workspace_id}/` as multipart `file`. The sheet lists invited and skipped rows with the reason. |
| CSV template | `GET /people/get-bulk-upload-template/{workspace_id}/` as bytes, saved through `MediaService.saveDocument` |

- **Edit details:** the member sheet's **Edit details** opens the web drawer's fields. Team is a dropdown of the workspace's teams; Reports to is a single-choice `TmsMemberPicker` without the person themselves. Admins can edit their own details. The sheet shows phone and location, and warns "Not set" for an unmapped member.
- **Permissions:** members see their role, can't open the sheets' actions, and see settings read-only. Nobody can change their own access, and admins can't change an owner's.
- **Routing:** `members`, `routines`, `approvalTypes` and `workspaceSettings` are on the live router allowlist.

### Tests

[`test/modules/admin/admin_test.dart`](../test/modules/admin/admin_test.dart) covers invite and routine validation, profile validation and the unmapped rule, filling members from the people directory, the `update-person` body and reply mapping, routine logs, the live member list with invites, the member action endpoints and bodies, the routine payload, and the settings payload.

[`test/modules/admin/workspace_identity_test.dart`](../test/modules/admin/workspace_identity_test.dart) covers renaming and the logo upload, and the name and image-type checks.

[`test/modules/admin/routine_dates_test.dart`](../test/modules/admin/routine_dates_test.dart) covers routine dates by frequency and the live `list-my-routines` mapping.

[`test/modules/admin/onboarding_test.dart`](../test/modules/admin/onboarding_test.dart) covers bulk invites skipping bad and duplicate rows, CSV column checks and row numbers, and the live onboarding routes, join requests and signup link.

### Not yet integrated

- **People:** team and manager on invite, and handing over work on deactivation. The app suspends and reactivates through `update-member-status`; the web's `deactivate-person` (with `handover_to_id` and a reason) and `reactivate-person` (with a role) aren't used yet. Reporting lines change from Edit details; the organogram stays read-only.
- **`location`:** `update-person` and `list-people` don't document `location`. The app sends and reads it as the web does, and the backend may ignore it.
- **Workspace:** the away-after-minutes default.
- **Routines:** logging opens and the CSV export.
- **Paging:** members, invites and routines load up to 100 each.

## Visitors

**Code:** [`lib/modules/visitors/`](../lib/modules/visitors/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/visit_pass.dart` | `VisitPass` (code, guest, purpose, date, status, arrival time, `canAnswer`), `GuestAnswer` (admit, hold, decline), `GuestInvite`, and `VisitorRefused`, which carries the server's reason. |
| Repository | `data/visitors_repository.dart` with `live_visitors_repository.dart` | `VisitorsRepository` and `visitorsRepositoryProvider`. |
| Controller | `application/visitors_controller.dart` | `visitorsProvider` loads my guests and polls every 8 s in live mode. `invite` and `answer` put the server's copy into the list. |
| Screen | `presentation/visitors_screen.dart` with `widgets/visitor_cards.dart` | "Waiting for you" (answer cards, then a confirmation once answered), "Expected", the invite sheet and the code/QR sheet. |

**Minimal loading:**

- **Guests:** one list request, refreshed on the guide's 8-second interval while the screen is open.
- **Default desk:** looked up only the first time someone invites, then kept.
- **Invite and answer:** put the returned pass into the list, with no reload.

### Live mode

| Screen action | Endpoint |
|---|---|
| Waiting for you / Expected | `GET /visitor/list-passes/{workspace_id}/?scope=mine` (a plain array). "Waiting" means `can_answer` and status `waiting` or `hold_over`. "Expected" means status `expected`, soonest first. |
| Come in / Wait 10 min / Not today | `POST /visitor/pass-action/{workspace_id}/{pass_id}/` `{ "action": "admit" }`, `{ "action": "hold", "minutes": 10 }` or `{ "action": "decline" }` |
| Invite a guest | `GET /visitor/list-desks/{workspace_id}/` once to find the default desk, then `POST /visitor/create-pass/{workspace_id}/` `{ guest_name, party_size: 1, purpose, desk_id, valid_on, arrived: false }`. The sheet shows the returned `code` and its QR. |

- **Invite time:** passes only store a date, so the invite's time goes at the start of the purpose ("11:00 · Vendor demo"). The desk sees it there.
- **Refusals:** a 403, 404 or 409 from an invite or answer throws `VisitorRefused`. The toast shows the server's sentence word for word, as the guide says.
- **Routing:** `visitors` is on the live router allowlist.

### Front desk

Owners and admins open **Front desk** from the Visitors header (`front_desk_screen.dart`, `frontDeskProvider`). It lists today's passes as At the desk now and Expected, plus In building now and the Visitor log. The desk can find a pass by code, arrive a guest, ask the host again, send them in, check them out or cancel the pass, and make a walk-in pass for today with a party size and desk.

| Screen action | Endpoint |
|---|---|
| Today's passes | `GET /visitor/list-passes/{workspace_id}/?scope=desk` |
| Find a code | `GET /visitor/find-pass/{workspace_id}/` |
| Arrived, Ask again, Send them in, Check out, Cancel pass | `POST /visitor/pass-action/{workspace_id}/{pass_id}/` with `arrive`, `ping`, `inside`, `leave` or `cancel` |
| New walk-in | `POST /visitor/create-pass/{workspace_id}/` with `arrived: true`, `party_size` and the chosen desk |


### Visitor setup

Owners and admins open **Visitor setup** from the front desk header or Workspace settings (`visitor_setup_screen.dart`, `visitor_setup_controller.dart`, `VisitorSetupRepository`). Its tabs:

- **Desks:** titled by workspace (Departments, Houses & blocks, Offices…). Add, edit and remove desks with a code prefix, directions, who answers, and the default for walk-ins.
- **QR code:** the permanent self check-in code with its link, Copy link and Regenerate. Regenerating asks for the current code to be typed first, and replaced codes are listed.
- **Settings:** the guest page, reasons for visit, consent and privacy link, what guests are asked, who they can pick as a host (everyone or owners and admins), when open visits close, and how long visits are kept. Below them, **Who can see guests** sets Security, Reception or No access.
- **Audit log:** admin actions, filtered by action.

| Screen action | Endpoint |
|---|---|
| Desks | `GET /visitor/list-desks/{workspace_id}/`, `PUT /visitor/save-desk/{workspace_id}/`, `DELETE /visitor/delete-desk/{workspace_id}/{desk_id}/` |
| Settings | `GET /guest-checkin/get-settings/{workspace_id}/`, `PUT /guest-checkin/update-settings/{workspace_id}/` |
| QR code | `GET /guest-checkin/list-entry-points/{workspace_id}/?include_inactive=true`, `POST /guest-checkin/regenerate-entry-point/{workspace_id}/{entry_point_id}/` `{ "confirmation" }` |
| Who can see guests | `GET /guest-checkin/list-access/{workspace_id}/`, `PUT /guest-checkin/set-access/{workspace_id}/{user_id}/` `{ "role" }` |
| Audit log | `GET /guest-checkin/list-audit-log/{workspace_id}/?action=` |

**Settings** also covers a hand-picked host list (`host_scope: custom` with `host_member_ids`) and the limits (`checkin_limit_per_ip`, `org_limit_per_10min`, `code_attempt_limit`, `flag_under_seconds`). The **QR code** tab lists **Locations** (each with its own code) and downloads the QR image or an A4 or Letter poster.

### Self check-in

**Self check-in** opens from the front desk header (`self_checkin_screen.dart`, `guest_visits_controller.dart`, `GuestVisitsRepository`). It shows guests who scanned the printed code:

- **Visitor log:** search by name, phone, email or code, a date range (today, yesterday, 7 or 30 days) and a status. Each visit opens a sheet with its details and, as `my-access` allows, Check out, Flag or Remove flag, Void and Delete. Export saves a CSV or Excel file.
- **In building now:** the head count (groups count every person) and a roll call with Check out, refreshed every 15 seconds.

| Screen action | Endpoint |
|---|---|
| What I may do | `GET /guest-checkin/my-access/{workspace_id}/` (`can_checkout`, `can_flag`, `can_void`, `can_delete`, `can_export`) |
| Visitor log | `GET /guest-checkin/list-visits/{workspace_id}/?date_from=&date_to=&status=&search=&page_size=100` |
| In building now | `GET /guest-checkin/in-building/{workspace_id}/` |
| Check out, flag, void | `POST /guest-checkin/checkout-visit/…`, `flag-visit/…` `{ "flagged", "note" }`, `void-visit/…` |
| Delete | `DELETE /guest-checkin/delete-visit/{workspace_id}/{visit_id}/` |
| Export | `GET /guest-checkin/export-visits/{workspace_id}/?format=csv\|xlsx` with the same filters |
| Locations | `GET list-locations`, `POST create-location`, `PUT update-location`, `DELETE delete-location` |
| QR image and posters | `GET get-entry-point-qr/…?format=png`, `GET get-entry-point-poster/…?paper=a4\|letter` |

Exports, QR images and posters need the token, so they are fetched as bytes through `authorizedDownloadProvider` (`lib/core/network/authorized_download.dart`), which uses the Dio stack's new `responseType` option on `get`, and saved with `MediaService.saveDocument`.

The desk and settings forms check what the server checks (a 2–60 character name, a 2–4 letter code, at least one person who answers, a full privacy link), and a 403, 404 or 409 shows the server's sentence.

### Tests

[`test/modules/visitors/visitors_test.dart`](../test/modules/visitors/visitors_test.dart) [`front_desk_test.dart`](../test/modules/visitors/front_desk_test.dart), [`visitor_setup_test.dart`](../test/modules/visitors/visitor_setup_test.dart) and [`guest_visits_test.dart`](../test/modules/visitors/guest_visits_test.dart) cover:

- **Live:** the list query, the default desk looked up once, the create-pass body, the hold-for-10-minutes payload, and a refusal surfacing the server's reason.

### Not yet integrated

The host invite supports desk, guest phone and party size. Walk-ins can select a host. Host answers support a note and a hold of 1–240 minutes. The Today section opens additional status actions. The desk accepts a code or a scanned pass URL, sorts the queue by status, and plays the configured notification tone on arrival decisions.

Guests open `/pass/:code` without signing in. Public reads and actions explicitly omit the bearer token. The page polls every eight seconds and refetches after arrival or departure. Set `PUBLIC_WEB_URL` to the deployed HTTPS **frontend** origin to enable shareable QR links and WhatsApp sharing. Without a configured origin the QR contains the pass path. The desk can scan with the camera on supported platforms. Deployment association for universal/app links and real-camera verification remain outstanding.

- **Self check-in:** live updates over `stream-visits` (the roll call refreshes every 15 seconds instead), the reason and host filters, a location's own visits, visit detail (`get-visit`), and pages past 100 visits.

## Profile & Settings

**Code:** [`lib/modules/profile/`](../lib/modules/profile/) and [`lib/modules/settings/`](../lib/modules/settings/)

| Layer | File | Role |
|---|---|---|
| Models | `profile/domain/profile.dart` | `ProfileSummary`, `Presence` (the four design statuses with their API values), `Badge` and `badgeFromKey`. |
| Repository | `profile/data/profile_repository.dart` with its live part | `profileRepositoryProvider`: `summary()` and `setPresence()`. |
| Repository | `settings/data/settings_repository.dart` with its live part | `settingsRepositoryProvider`: notification switches and `saveAppearance()`. `DeviceNotices` stores the switches that only affect this phone. |
| Controllers | `profile/application/profile_controller.dart`, `settings/application/settings_controller.dart` | `profileProvider`; `settingsNoticesProvider`, which shows a change at once and reverts it if the save fails; `settingsActionsProvider` for the profile, theme, language and sign-out. |
| Screens | `profile/presentation/profile_screen.dart` (+ `widgets/profile_header.dart`), `settings/presentation/settings_screen.dart` | Same layout as before, now driven by the controllers. |

**Reused, not duplicated:**

- **Profile edit:** `ProfileSetupRepository.saveProfile`.
- **Email and password changes:** `showAccountAction` with `AccountAction.requestEmailChange` and `changePassword`.
- **Sign-out:** `AccountSession.signOut`.
- **Account data:** name, email and birthday come from the signed-in `Account`, so Settings makes no request for them.

**Minimal loading:**

- **Profile:** four parallel requests, once per visit. A status change updates the page in place.
- **Settings:** one request (notification preferences). Profile, theme and language saves update the session `Account` from the server's reply.

### Live mode

| Screen action | Endpoint |
|---|---|
| Profile (person, manager, reports, team) | `GET /people/get-person/{workspace_id}/{me}/` |
| Role chips | `GET /people/my-context/{workspace_id}/` (`role`, `is_line_manager`, `is_project_manager`, `is_team_lead`) |
| Points, level, streak, badges | `GET /gamification/get-profile/{workspace_id}/{me}/` |
| My status | `GET /people/list-statuses/{workspace_id}/` (my row) |
| Set status | `PUT /people/set-status/{workspace_id}/` `{ "presence" }` |
| Edit profile | `PATCH /auth/update-profile-json/` `{ first_name, last_name, job_title }` |
| Theme / language | `PATCH /auth/update-profile-json/` `{ "theme" }` / `{ "language" }` |
| Notification switches | `GET` / `PUT /notification/{get,update}-preferences/{workspace_id}/` |
| Change email | `POST /auth/request-email-change/` |
| Change password | `POST /auth/update-password/`, then sign out, since the server revokes every token |

- **Status mapping:**
  - Available is `available`, In a meeting is `meeting`, Focusing is `dnd`, and Out of office is `leave`.
  - On read, `busy` shows as In a meeting, and `away` or `offline` show as Out of office.
- **Badges:** server keys are matched to the five design badges.
- **Notification switches:**
  - Reviews & mentions maps to `submitted`, `returned`, `approved` and `mention`.
  - Daily report reminder maps to `reminder`.
  - Each event's `email` setting is kept as it was.
  - Push notifications, Quiet hours and Sounds & vibration are device settings and are stored on the phone.
- **Theme:** "System" has no server value, so it stays on the phone.
- **Manager row:** opens the chat inbox.
- **Routing:** `profile` and `settings` are on the live router allowlist.

### Tests

- [`test/modules/profile/profile_test.dart`](../test/modules/profile/profile_test.dart):
  - badge key mapping;
  - the live summary combining all four responses;
  - the set-status payload.
- [`test/modules/settings/settings_test.dart`](../test/modules/settings/settings_test.dart):
  - device switches;
  - the server switch payload, which keeps email choices;
  - a failed switch reverting;
  - theme saving, with System kept local.

### Not yet integrated

- **No API:**
  - best streak;
  - the 15-week streak history grid (hidden in live mode);
  - a "system" theme.
- **Not in the mobile design:**
  - status note and end time (`custom` and `until`);
- **Chat:** the manager row opens the inbox, not a direct conversation with the manager.
- **Sign in again:** the language and theme saved to the account aren't applied on the next sign-in.

## Search

**Code:** [`lib/modules/search/`](../lib/modules/search/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/search.dart` | `SearchResults` with `SearchTask` (a `TaskItem`), `SearchProject` (a `ProjectItem`) and `SearchPerson`. |
| Repository | `data/search_repository.dart` with its live part | `searchRepositoryProvider`: `search(query)`, `featured()` and `suggestedRecent`. |
| Controller | `application/search_controller.dart` | `searchResultsProvider(query)`; `searchFeaturedProvider` for "Jump to"; `recentSearchesProvider`, which keeps the last 5 searches on the phone. |
| Screen | `presentation/search_screen.dart` (+ `widgets/search_results.dart`, `widgets/search_open.dart`) | Same layout. Quick actions filter as you type. Server results load 300 ms after typing stops. |

**Minimal loading:**

- **When it searches:** one parallel set of 3 requests per settled query. Queries under 2 characters send nothing.
- **While loading:** earlier results stay on screen until the new ones arrive.
- **Task results:** a found task opens straight into Task detail, since the list item is the full task. No `get-task` request is made.
- **Quick actions:** local commands. They route to their screens and make no request.
- **Reused parsers:** `taskItemFromJson` and `projectItemFromJson`. The second is newly exposed from the Projects live repository.

### Live mode

| Group | Endpoint |
|---|---|
| Tasks | `GET /task/list-tasks/{workspace_id}/?search={q}&page_size=5` |
| Projects | `GET /project/list-projects/{workspace_id}/?search={q}&page_size=5` |
| People | `GET /people/list-people/{workspace_id}/?search={q}&page_size=5` |
| Message a person | `POST /chat/start-dm/{workspace_id}/` (through `ChatRepository.start`), then Conversation |
| Messages | `GET /chat/search-messages/{workspace_id}/?q={q}&page_size=20`; a result opens its conversation (see Chat) |
| Open a project | Project detail, through `openedProjectProvider` |

- **People:**
  - Only `active` members appear. Pending invites and signup requests are left out because they can't be messaged.
  - The detail line is job title · team.
- **Detail lines:**
  - Tasks show reference · status.
  - Projects show health · progress.
- **Before typing:**
  - "Jump to" is empty, because there is no "recent projects" endpoint.
  - Recent chips start empty and fill as you open results.
- **Errors:** a failure shows its typed message below the results.
- **Routing:** `search` is on the live router allowlist.

### Tests

- [`test/modules/search/search_test.dart`](../test/modules/search/search_test.dart):
  - featured projects and recent persistence;
  - the live fan-out paths and query parameters, parsing, and pending people filtered out;
  - no requests for short queries.
- `test/widget_test.dart`: typing "webhook" shows TK-142 after the debounce.

### Not yet integrated

- **In-flight requests:** a superseded request isn't cancelled at the network level; its result is simply dropped.
- **"Jump to":** has no live content.

## Voice commands

**Code:** [`lib/modules/voice/`](../lib/modules/voice/). **Contract:** [`voice_docs.md`](../design/backend/docs/voice_docs.md). **Catalog:** [`assets/voice/voice_destinations.json`](../assets/voice/voice_destinations.json), the app's copy of the backend's `tms/voice/voice_destinations.json`.

The mic beside Home's search bar no longer searches. The person says what they want to do, the phone turns it into text, and the backend picks a destination from the catalog. The app then opens that page.

| Layer | File | Role |
|---|---|---|
| Models | `domain/voice_catalog.dart`, `domain/voice_command.dart`, `domain/voice_match.dart` | The catalog (destinations, actions, params). `VoiceCatalog.check` drops what the app's copy doesn't allow. `VoiceRequest`/`VoiceCommand` follow the contract. `bestVoiceMatch` finds spoken names. |
| Repository | `data/voice_repository.dart` with its live part | `voiceCatalogProvider` reads the bundled catalog. `voiceRepositoryProvider.resolve(request)`. |
| Controller | `application/voice_command_controller.dart` | `voiceCommandProvider`: listening → resolving → done, unmatched or failed. |
| Lookups | `application/voice_targets.dart`, `application/voice_prefill.dart` | Turn spoken task, project, team and person names into the opened item, and fill the new task form. |
| Handoff | `application/voice_handoff.dart` | `voiceHandoffProvider`: params the opened page takes once, such as a task title or message text. Expires after a minute. |
| Screen | `presentation/voice_command_sheet.dart`, `presentation/voice_command_runner.dart` | `VoiceCommandButton` on Home. The sheet listens, shows what was heard and any question back. The runner opens the page and confirms data changes. |

### Live mode

| Step | Endpoint |
|---|---|
| Resolve | `POST /voice/resolve-destination/{workspace_id}/` with `transcript`, `locale` (app language) and `now` (device time with its UTC offset) |
| Task by name | `GET /task/list-tasks/{workspace_id}/?search=` (through Search) |
| Project by name | `GET /project/list-projects/{workspace_id}/?search=` (through Search) |
| Team by name | `GET /team/list-teams/{workspace_id}/` (through `teamsProvider`) |
| Person by name | The chat directory first, then `GET /people/list-people/{workspace_id}/?search=` and `POST /chat/start-dm/{workspace_id}/` |

- **What's sent:** `timezone` and `roles` are left out. The backend uses the workspace's zone and derives `member`/`admin`/`desk_staff` from the membership. `live` uses its default, `true`.
- **Checking the answer:** the backend already filters the catalog. The app checks again against its own copy for the active workspace kind:
  - An unknown destination becomes no match.
  - An unknown action only opens the page.
  - Unknown params and invalid enum, date or time values are dropped.
  - An action missing a required param only opens the page.
- **No match:** `matched: false` shows `clarify` (or `reply`), what was heard, **Try again**, and **Search instead**, which searches for the words.
- **Failures:** auth and workspace errors (`401`/`403`/`404`) show their typed message. AI problems come back from the server as no match.

**What each answer does:**

| Destination / action | In the app |
|---|---|
| Any destination | Opens its route, with its catalog query (for example `/workspace/plan?section=invoices` or `/setup?from=switch`). The server's `reply` shows as a message. |
| `search` + `query` | Search, with the words in the box. |
| `tasks` + `scope`/`status`/`priority` | Tasks with those filters. |
| `task`, `project` (+ `section`), `team`, `conversation` | Finds the item by name and opens it. When nothing matches, the list opens and says so. |
| `new_task` · `prefill` | The form, filled: title, description, assignee ("me" or a name), due date, priority, and project or team. |
| `chat` · `new_conversation` | Opens or starts the direct message. |
| `conversation` · `send_message` | Opens the chat with the message in the composer. The person taps Send. |
| `journal` · `new_note` | Opens the composer with the words. |
| `attendance` · `clock_in` / `clock_out` | Opens Attendance, asks first, then clocks in or out. |
| `settings` · `set_theme` | Saves the theme as Appearance does. |
| `go_back` / `sign_out` | Goes back / opens the sign-out confirmation. |
| Other actions that change data | The page opens with "Here's the page. Finish it here." Voice never deletes, pays, removes anyone or signs out on its own. |

### Tests

- [`test/modules/voice/voice_test.dart`](../test/modules/voice/voice_test.dart):
  - every catalog route and section exists in the app;
  - answer checking;
  - the live request path and body;
  - phone-side matching, name matching, new task prefill, the one-time handoff and the sheet's phases.
- [`test/modules/voice/voice_command_flow_test.dart`](../test/modules/voice/voice_command_flow_test.dart): Home's mic:
  - cancel, retry, a spoken search and opening a page;
  - no match → Search instead;
  - a filled new task;
  - a task not found;
  - the clock-in confirmation.

### Not yet integrated

- **Actions done on the page:** approving or returning work, starting, submitting or completing a task, task comments, birthday cards, guest and member invites, switching workspace, uploads and new calendar events open their page for the person to finish.
- **Params not applied:**
  - the Tasks `project` filter;
  - Calendar's `meeting`;
  - Projects' `health`;
  - Files' `query`;
  - Attendance, Reports and Performance tabs and periods;
  - the setup `kind`;
  - the language choice;
  - New project's `name`;
  - Family task and section `add` fields.
- **Family roles:** `family_parent`/`family_child` aren't sent. The mic is only on the Business Home.

## More (business)

**Code:**
- [`lib/modules/workspace/presentation/more_screen.dart`](../lib/modules/workspace/presentation/more_screen.dart)
- `widgets/more_live.dart`

| Row | Live |
|---|---|
| Me (name · job · status) | Signed-in `Account`, with no request, plus `myPresenceProvider`: one `GET /people/list-statuses/{workspace_id}/` |
| Workspace + Switch | `activeLiveWorkspaceProvider`. Switch lists the approved workspaces from `accountWorkspacesProvider` (already loaded) and selects one with `liveWorkspaceSelectionProvider`, then opens Home. |
| Notifications badge | `notificationUnreadProvider`, `GET /notification/get-unread-count/{workspace_id}/`. Hidden at 0. |
| Sign out | `AccountSession.signOut` → Welcome; opens even if the server call fails |

- **Presence:** `ProfileRepository.presence()` is new. It loads my status alone. Setting a status on Profile refreshes it.
- **Routing:**
  - `more` is on the live router allowlist.
  - The live Home tab bar's More tab now opens More instead of the Account screen.

### Tests

- **`profile_test.dart`:** the live presence read makes one request.

### Not yet integrated

- **Pending workspaces:** the Account screen (pending and rejected workspaces, email verification) is no longer reachable from the live More tab. The live switcher lists approved workspaces only.
- **Tools grid:** routes to screens that are already integrated. The tools aren't filtered by role (`my-context`).
- **Status dot:** the online dot on the avatar applies only to non-business workspaces, as before.

## Individual: shared space layer

**Code:** [`lib/modules/individual/`](../lib/modules/individual/)

This is the shared space layer for Individual Clients, Time, Invoices and
Proposals. Gigs and Tasks use their dedicated repositories.

| Layer | File | Role |
|---|---|---|
| Repository | `data/individual_space_repository.dart` with its live part | `individualSpaceRepositoryProvider`: `load`, `add`, `setStatus`, `pay` and `remove`. Each returns the whole updated `LocalWorkspace`. It also holds `individualSpaceModules`, which maps a section to its API module, and `UnsupportedSpaceSection`. |
| Controller | `application/individual_space.dart` | `individualSpaceProvider(workspaceId)` loads the space and serializes writes that return a space snapshot. Successful writes replace that snapshot. `section(s)` lists one section's records. |

**Why it returns `LocalWorkspace`:**

- The section screens already render `LocalWorkspace` records.
- The live Home already projects the server payload into that model (`projectLiveWorkspace`).
- So both modes feed the same screens, and the projection is reused rather than copied.

### Live mode

| Purpose | Endpoint |
|---|---|
| Space (Clients, Invoices, Time, Proposals) | `GET /home/get-space/{workspace_id}/` |
| Tasks | `GET /task/list-tasks/{workspace_id}/?scope=mine&sort_by=due&sort_dir=asc&page_size=100` |
| Add / status / pay / remove | `POST /home/space-action/{workspace_id}/` `{ action, module, fields \| item, status \| amount }` |

- **Loading:** the two reads run in parallel.
  - The space must load. If it fails, the result is a typed `AccountFailure`.
  - Tasks can fail on its own; its section is then left empty.
  - Gigs load separately; see "Individual: Gigs".
- **Actions:** `space-action` returns the full space. The repository swaps only the space payload, keeping the loaded Tasks, and projects again. No reload follows.
- **Gigs and Tasks:** they use the Projects and Tasks APIs. Passing either to a space action throws `UnsupportedSpaceSection`.
- **Field mapping:**
  - Money is sent as naira decimal strings (`"1234.56"`).
  - Time is sent as `hours` and `billable`.
  - The record's person becomes `client` for Invoices, Time and Proposals, and `owner` elsewhere. That matches how the projection reads it back.
  - Statuses map to `open`, `doing`, `done`, `yes`, `no`, `maybe` and `invited`.
- **Workspace check:** a workspace ID other than the active live workspace is refused before any request.

### Tests

[`test/modules/individual/individual_space_test.dart`](../test/modules/individual/individual_space_test.dart) covers:

- **Field mapping.**
- **Live load:** the parallel load and its projection.
- **Live actions:** the pay payload, keeping Gigs and Tasks after an action, and refusing Gigs actions.
- **Live failures:** Gigs failing on its own, the space failing, and a foreign workspace ID.

The live route allowlist includes all six Individual sections. See each
section's integration notes for its API coverage.

## Individual: Gigs

**Code:**
- `lib/modules/individual/data/gigs_repository.dart`, with its live part
- `application/gigs_controller.dart`
- `presentation/gigs_screen.dart`
- `presentation/widgets/gig_edit_sheet.dart`
- `application/new_gig.dart`, `presentation/new_gig_screen.dart` and `widgets/new_gig_stages.dart` (New gig)

| Layer | Role |
|---|---|
| `GigsRepository` | `gigs`, `start(GigDraft)`, `save(gig, GigEdit)` and `toggleMilestone`. `gigFromJson` maps a project and its milestones to the gig record the card already renders, including each milestone's ID (`mid{i}`). |
| `gigsProvider(workspaceId)` | Async controller that lists the running gigs, newest first. `start`, `save`, `recover` and `toggleMilestone` return a `GigOutcome` (`saved`, `partial`, `invalid`, `failed` or `fromTasks`) and replace only the changed gig. |
| Partial saves | `GigPartlySaved` carries the gig as the server now holds it. Milestones that still need adding are kept in the gig's `missing` field (`missingMilestones`, `withMissingMilestones`). |
| `create(GigPlan)` | Creates a gig from New gig. `GigPartlySaved.planSaved` is false when the plan didn't save, which returns `GigOutcome.planMissing`. |
| `newGigProvider(workspaceId)` | The New gig form: a gig template or Blank, name, what will be delivered, start and end dates (today and +14 days), people, and stages of tasks (1–60 days each, a stage can be a milestone). `plan()` turns the stages into the web's plan with `buildPlan`: each stage with tasks is a deliverable after the one before, marked stages are milestones, and the end date dates the last one. Create needs a name of 2+ characters, at least one task and an end on or after the start, as on the web. |
| Screen | Same layout, plus two additions. There is a loading state and a retry card when the first load fails. Each card gains an edit button (Gig details) and, when milestones are missing, a notice with Retry. |

**Minimal loading:**

- **List:** one projects request, then one milestones request per gig, all in parallel.
- **Starting a gig:** builds the new gig from the create responses and adds it to the top, with no reload.
- **New gig:** opens full screen at `/gigs/new?workspace=…&template=…` from a template card, the header's add button and the Home quick add's Start a gig. It replaces the old one-tap template start.
- **Editing:** sends only the fields and milestones that changed, then makes one `get-project` read so the card shows exactly what was saved.

### Live mode

| Action | Endpoint |
|---|---|
| Running gigs | `GET /project/list-projects/{workspace_id}/?mine=true&page_size=100` |
| Each gig's milestones | `GET /project/list-milestones/{project_id}/?page_size=100` |
| New gig | `POST /project/create-project/{workspace_id}/` `{ name, description, owner_id, member_ids, health: on_track, visibility: public, approval_policy: pm, color, start_date, target_date: end date }`, then `PUT /project/update-plan/{project_id}/` `{ base_version: 1, plan }`, then `POST /project/create-milestone/{project_id}/` for each milestone `{ name, due_date, position }` |
| Start from a template (no longer reachable from the app) | `POST /project/create-project/{workspace_id}/` `{ name, description, health: on_track, start_date: today, target_date: +21 days }` |
| Template milestones | `POST /project/create-milestone/{project_id}/` ×3, `{ name, due_date: +3/+10/+21 days, position }` |
| Edit details | `PUT /project/update-project/{project_id}/` with only the changed `name`, `description` (null clears it) and `health` (`on_track` or `at_risk`) |
| Remove a milestone | `DELETE /project/delete-milestone/{project_id}/{milestone_id}/` |
| Rename, re-date or reorder a milestone | `PUT /project/update-milestone/{project_id}/{milestone_id}/` `{ name, due_date, position }` |
| Add a milestone | `POST /project/create-milestone/{project_id}/` `{ name, due_date, position }` |
| Read back after an edit | `GET /project/get-project/{project_id}/` (project with `milestones`) |

- **Mapping:**
  - Health `at_risk` and `off_track` show as "at risk".
  - Tasks done comes from `stats.progress`, and Accepted from `stats.first_time_right_rate`.
  - The next milestone comes from `next_milestone`.
  - Milestones are ordered by `position`.
- **Milestone ticks:**
  - The server completes a milestone from its tasks; it has no done flag.
  - A milestone shows done once it has tasks and `progress` is 100.
  - Tapping one shows "Milestones complete when all their tasks are done." No request is made.
- **Gig details sheet:**
  - Edits the name, description, On track or At risk, and the milestones (rename, due date, add, remove).
  - A gig needs a name, and its milestones need distinct, non-empty names. Otherwise nothing is sent.
- **Partial start:**
  - If a template milestone fails after the project is created, the gig still appears with the milestones that saved.
  - The later milestones aren't attempted; they're kept as missing, and the card shows "N milestones weren't saved" with Retry.
  - Retry creates only the missing ones, at their positions.
- **Partial edit:**
  - A failed write doesn't stop the others.
  - The gig is read back so it shows what saved, failed new milestones are kept for Retry, and the toast says some changes didn't save.
  - A 401 still signs out.
- **Missing milestones:** these are kept with the gig in memory only. After a reload the gig shows what the server holds, and the missing milestones can be added again in Gig details.
- **Routing:**
  - In live mode, `workspacePlan` uses a shell of the active live workspace (`liveWorkspaceShell`) instead of the local store.
  - The router allows Individual sections listed in `liveWorkspaceSections`.
  - Other sections stay closed until they're integrated.

### Tests

- [`test/modules/individual/gigs_test.dart`](../test/modules/individual/gigs_test.dart):
  - project and milestone mapping;
  - the list requests;
  - start order, payloads and no reload;
  - milestone taps make no request;
  - a failed start;
  - New gig's project, plan and milestone payloads in order, and a failed plan still showing the gig.
- [`test/modules/individual/new_gig_test.dart`](../test/modules/individual/new_gig_test.dart): template and blank stages, task days, the create rules, and the plan built from the stages.
- [`test/modules/individual/gig_editing_test.dart`](../test/modules/individual/gig_editing_test.dart):
  - a partial start, and Retry adding only the missing milestones at the right positions;
  - edits sending only what changed, then one read;
  - an unchanged gig sending no writes;
  - a partial edit keeping the failed milestone for Retry;
  - invalid edits sending nothing.

### Not yet integrated

- **Client:** a project has no client field, so the template's client isn't saved in live mode and the card shows none.
- **Gig details layout:** the mobile design has no gig detail screen. The sheet uses the shared design components and edits only what the API supports.
- **Off track:** the sheet offers On track and At risk. A server `off_track` shows as At risk, and stays unchanged unless health is edited.
- **Dates and members:** project start and target dates, members and the alternate PM aren't edited from the sheet. Project access stays in the share sheet.
- **Finished gigs:** projects have no done status, so every listed project shows as running.
- **Plan and milestones:** the docs don't say whether a saved plan's milestones appear in `list-milestones`, which the gig card reads, so New gig also creates them as milestone rows. If the server turns out to mirror plan milestones, drop those calls to avoid duplicates.
- **Invited people:** inviting from New gig opens the workspace invite sheet. Invitees are still pending, so they can't be added to the gig until they join (the picker lists active members).
- **Failed plan:** when `update-plan` fails, the gig still exists without its stages and tasks. Mobile reports it but has no retry; the server builds a Simple plan when the plan is first opened.

## Individual: Time

**Code:**
- `lib/modules/individual/application/time_controller.dart`
- `focus_timer.dart`
- `presentation/time_screen.dart`
- `presentation/widgets/time_entry_sheets.dart`

Time is the first section on the shared space layer:

- **Reading:** `timeSummaryProvider` is now worked out from `individualSpaceProvider` by `timeSummaryOf(space)`.
- **Logging:** the focus timer saves through `individualSpaceProvider(...).add`.
- **Manual entries:** the header's add button and the Logged heading's Log time button (which replaced Bill it) open a Log time sheet that matches the web dialog: task, client (typed, with Active clients and Admin as quick picks), date, hours (decimal, default 1) and Billable. Task and client are required, and hours must be over 0 and at most 24. `TimeActions.log` saves it.
- **Deleting:** tapping a logged entry opens its details. Delete entry, after a confirmation, calls `TimeActions.remove`.
- **Screen:** shows a loading state, or a retry button if the space fails to load. The layout is otherwise unchanged.

**Minimal loading:** the totals, the client list, the hourly rate and the entries all come from the one space load. Logging an entry replaces the space with the server's reply, with no reload.

### Live mode

| Action | Endpoint |
|---|---|
| Entries, clients, rate | `GET /home/get-space/{workspace_id}/` (the `time` module with its `rate`, and the `clients` module) |
| Stop the timer / log by hand | `POST /home/space-action/{workspace_id}/` `{ action: add, module: time, fields: { title, client, date, hours, billable } }`, the same fields the web's Log time dialog sends |
| Delete an entry | `POST /home/space-action/{workspace_id}/` `{ action: remove, module: time, item }` |

- **Timer entries:**
  - Rounded to the nearest 15 minutes, with a minimum of 15.
  - A chosen client means billable. Admin means not billable, and is sent as the client `Admin`, as before.
- **Manual entries:**
  - Up to 24 hours, on today or an earlier day. Other entries are refused with a message and nothing is sent.
  - Admin time is never billable. For a client it's billable unless switched off.
- **Running timer:**
  - Kept on the phone by its start time, client and choice (`individual.timer.<workspace_id>` in `SharedPreferencesService`).
  - A timer started before the app closed resumes with the right elapsed time when Time opens again.
  - Stopping it logs the entry and clears the saved start.
  - A failed save keeps the timer running from the same start.
- **Billable clients:** Time uses the same Active stage as Clients. This includes people with status `yes` and older rows with `open` or `doing`. Lead, Past and Invited clients do not appear in the billable picker.
- **Billable toggle:** `space-action` can't edit a logged entry. Tapping the toggle shows "Billing is set when time is logged and can't be changed here." No request is made.
- **Routing:** `time` is open in live mode through `liveWorkspaceSections`.

### Tests

- [`test/modules/individual/time_test.dart`](../test/modules/individual/time_test.dart):
  - weekly totals, rate value and billable clients from a live space;
  - the timer's `space-action` payload;
  - the toggle sending nothing;
  - manual entry payloads, including Admin time never being billable;
  - refused manual entries (no title, a future day, over 24 hours) sending nothing;
  - the delete payload;
  - a running timer resuming after the app closes, and a failed save keeping it running.

### Not yet integrated

- **Editing entries:** a logged entry can't be edited, because `space-action` has no edit action. Delete it and log it again instead. Needs backend support.
- **Hourly rate:** can't be set from mobile. It's read from the `time` module. Needs backend support.
- **Timer across devices:** the running timer is saved on one phone only, because the server has no timer.

## Individual: Invoices

**Code:**

| File | Role |
|---|---|
| `individual/data/invoice_documents_repository.dart` | Live `InvoiceDocumentsRepository`: `open` and `save` the invoice document. |
| `individual/application/individual_space.dart` | Serializes invoice creation, document retry and space changes. `invoiceDocumentProvider` loads the document for preview. |
| `individual/application/invoice_recovery.dart` and `data/invoice_recovery_store.dart` | Stage and clear pending drafts in secure storage, scoped to the backend, signed-in account and workspace. |
| `individual/application/new_invoice.dart` | The New invoice sheet's data, now from the shared space. |
| `workspace/application/workspace_writer.dart` | The record-change interface the generic section screen saves through. |
| `workspace/presentation/widgets/live_invoice_preview.dart` | Loads the live document for preview. The New invoice sheet and invoice details offer recovery when a draft is pending. |

The Invoices list is the generic section screen (`WorkspaceInvoiceList`). It keeps its layout.

- **Creating on mobile is blocked.** New invoice (the list's add and empty-state buttons, and the quick add) opens `showInvoicesOnWeb` (`widgets/web_only_sheet.dart`), which says to create invoices on the web. Opening invoices, previews and recording payments still work. The New invoice sheet and its endpoints below are kept for when creation returns to the app.

- **Reading:** a live Individual workspace's section screen renders the loaded `individualSpaceProvider` space, not the local store.
- **Writing:** saves go through `WorkspaceWriter`, which in a live Individual workspace is `IndividualSpace`, which refuses changes the API can't make with `WorkspaceChangeUnavailable` ("This change can't be saved to your workspace yet.").

**Minimal loading:**

- **List:** comes from the one space load, with total, paid, client and due date per row.
- **Document:** lines, discount and VAT load only when you open the preview or edit the invoice.
- **Writes:** creating or recovering a document caches its lines on the existing row without reloading the list or changing the row's server totals.

### Live mode

| Action | Endpoint |
|---|---|
| List | `GET /home/get-space/{workspace_id}/` (the `invoices` module) |
| New invoice | `POST /home/space-action/` `{ action: add, module: invoices, fields: { title: INV-###, client, amount, date } }`, then `PUT /home/save-invoice/{workspace_id}/{new_item_id}/` with one line |
| Recover a pending document | `GET /home/get-invoice/{workspace_id}/{item_id}/` for the row already created. If the document is missing or empty, retry `PUT /home/save-invoice/{workspace_id}/{item_id}/` with the staged draft. |
| Preview / edit | `GET /home/get-invoice/{workspace_id}/{item_id}/` |
| Save an edit | `PUT /home/save-invoice/{workspace_id}/{item_id}/` `{ number, issue_date, due_date, bill_to_name, items[{description, qty, rate}], tax_rate, discount, notes, payment_details }` |
| Record payment | `POST /home/space-action/` `{ action: pay, item, amount }` |
| Mark paid / status | `POST /home/space-action/` `{ action: status, item, status }` |
| Remove | `POST /home/space-action/` `{ action: remove, item }` |

- **Money:** the current mobile mapping treats line `rate` and `discount` as naira. This is a client assumption. `tax_rate` is sent as a percentage.
- **New invoices:** the new row's ID is the invoice ID that wasn't in the space before the `add`.
- **Editing:** the record form loads the document first, so saving doesn't drop existing lines.
- **Recovery:** after the row is created, the app retains its ID, document payload
  and original issue date before attempting the first document write. If the
  write fails, **Retry document save** is available from the creation sheet or
  the invoice row, including after reopening the app on the same account and
  device. A retry recognizes a server document with existing lines and keeps
  it. Recovering or removing the invoice clears the local draft.

### Tests

[`test/modules/individual/invoices_test.dart`](../test/modules/individual/invoices_test.dart) covers:

- **Document mapping:** both directions.
- **Create:** the order (add, then save the document) and its payloads, with no reload.
- **Edit:** saves only the document.
- **Pay:** the pay payload.
- **Refusals:** an edit the server can't make sends nothing.

[Recovery fixtures](../test/modules/individual/invoice_recovery_test.dart) verify
persistence across app sessions, account isolation, retry without a second
create, and a lost response after the backend saved the document.
[Widget coverage](../test/modules/individual/invoice_recovery_widget_test.dart)
exercises reopening the creation sheet and retrying.

### Not yet integrated

- **Row fields and rate units:** the backend docs and the deployed OpenAPI
  schema describe `save-invoice` as a document save. They specify neither
  the units of line `rate` and `discount` nor whether saving a document
  updates the invoice row's `amount`. Changes to the existing editing and
  conversion behavior await backend source or a fixture write followed by a
  fresh space read.
- **Design fields:** the document's `style`, `accent`, logo and `from_*` aren't edited from mobile. They aren't in the mobile design.
- **Recovery without a local draft:** rows created before this recovery
  feature, on another device, or immediately before the app is interrupted
  during row creation cannot restore the original unsaved document. If a
  secure storage write fails, the open app can still retry an in-memory draft.

## Chat

**Code:** [`lib/modules/chat/`](../lib/modules/chat/)

| Layer | File | Role |
|---|---|---|
| Models | `domain/chat_models.dart`, `domain/chat_manage.dart` | Conversation rows, contacts, chat requests and messages. Live rows carry the server conversation `id`, the last message's time and id, the DM peer's id, `is_external` and `blocked_by_me`. `chat_manage.dart` adds `ChatConversationInfo`, `ChatSearchHit` and `ChatReportReason`. |
| Repository | `data/chat_repository.dart` with `live_chat_repository.dart` | `ChatRepository` and `chatRepositoryProvider`. |
| Conversation menu | `data/chat_manage_repository.dart` with `live_chat_manage.dart` | `chatManageRepositoryProvider`: details, mark unread, hide, delete or leave, members, report, block and unblock, the block list, message search and external conversations. |
| Menu actions | `application/chat_manage.dart` | `chatManageProvider` (each action reloads the inbox), `chatConversationInfoProvider`, `chatBlockedProvider`, `chatMessageSearchProvider` and `chatExternalProvider`. |
| Inbox | `data/chat_directory.dart` | `chatDirectoryProvider` loads the inbox and refreshes it while live. |
| Conversation | `application/chat_thread.dart` | `chatThreadProvider(conversationId)` loads, polls, sends, marks read and toggles reactions. |
| Prototype threads | `application/chat_session.dart` | Local state for the prototype's sample threads. Rows without an `id` keep using it. |
| Screens | `presentation/chat_screens.dart`, `presentation/conversation_screen.dart`, `presentation/widgets/live_thread.dart` | The inbox and conversation. A row with a server `id` opens the live thread, so the screen branches on data, not on the environment. |

### Live mode

| Screen action | Endpoint |
|---|---|
| Inbox | `GET /chat/list-conversations/{workspace_id}/?page_size=100` |
| Chat request card | `GET /chat/list-chat-requests/?page_size=1` |
| Accept / Decline | `POST /chat/accept-chat-request/{conversation_id}/`, `POST /chat/decline-chat-request/{conversation_id}/` |
| Compose search (2+ characters, after a short typing pause) | `GET /chat/search-people/{workspace_id}/?q=…&page_size=20` |
| New direct message | `POST /chat/start-dm/{workspace_id}/` `{ "user_id" }` |
| New group | `POST /chat/create-conversation/{workspace_id}/` `{ "kind": "group", "title"?, "member_ids" }` |
| Conversation feed | `GET /chat/list-messages/{conversation_id}/?order=desc&page=1&page_size=50`, reversed for display |
| Send | `POST /chat/send-message/{conversation_id}/` as multipart `body` |
| Read state | `POST /chat/mark-read/{conversation_id}/` `{ "message_id" }` with the newest message |
| Reactions: the emoji row in the long-press sheet, or tapping a reaction chip | `POST /chat/toggle-reaction/{message_id}/` `{ "emoji" }` |
| Pin / unpin (long-press sheet) | `PATCH /chat/pin-message/{message_id}/` `{ "pinned" }` |
| Edit my message | `PATCH /chat/edit-message/{message_id}/` `{ "body" }` |
| Delete my message (after a confirm) | `DELETE /chat/delete-message/{message_id}/` |
| Details sheet (header ⋯): pinned messages | `GET /chat/list-pinned-messages/{conversation_id}/?page_size=50` |
| Details sheet: shared files | `GET /chat/list-conversation-files/{conversation_id}/?page_size=50` |
| Details sheet: notifications (all, mentions only, muted) | `PUT /chat/update-conversation-state/{conversation_id}/` `{ "is_muted", "mentions_only" }` |
| Details sheet: pin the conversation to the top of the inbox | `PUT /chat/update-conversation-state/{conversation_id}/` `{ "is_pinned" }`, then the inbox reloads |
| Reply (quote) from the long-press sheet | `POST /chat/send-message/{conversation_id}/` with `reply_to_id`. The quote shows above the composer until sent or cancelled, and `reply_to` shows as a quote block in the bubble. |
| Reply in thread, or tap "N replies" | `GET /chat/list-thread-replies/{message_id}/?page=1&page_size=50`, and sending posts with `thread_root_id`. In a channel, "Also send to the channel" adds `also_send_to_channel=true`. The conversation reloads after a reply so the root's count updates. |
| Details sheet: linked tasks (tap one to open it) | `GET /chat/list-linked-tasks/{conversation_id}/?page_size=50`, then `GET /task/get-task/{task_id}/` to open it |
| Groups tab: chat groups | `GET /chat/list-groups/{workspace_id}/?page_size=100`, shown above the channels. Workspace managers see **New group**. |
| Group sheet | `GET /chat/get-group/{group_id}/` for channels and people |
| New group (name, description, private, members can add channels, people) | `POST /chat/create-group/{workspace_id}/` with a colour and glyph from the name and `members: [{ user_id, role: "member" }]` |
| Edit / delete group (owners and workspace managers) | `PUT /chat/update-group/{group_id}/`, `DELETE /chat/delete-group/{group_id}/` |
| Join / leave | `POST /chat/join-group/{group_id}/`, `POST /chat/leave-group/{group_id}/` |
| Add people, make owner or member, remove | `POST /chat/add-group-member/{group_id}/` `{ user_ids, role }`, `PATCH /chat/set-group-member-role/{group_id}/{membership_id}/`, `DELETE /chat/remove-group-member/{group_id}/{membership_id}/` |
| New channel (opens it) | `POST /chat/create-channel/{group_id}/` `{ name, description, is_private, member_ids? }` |
| Details sheet: people in a group chat | `GET /chat/get-conversation/{conversation_id}/` (`members[].user`, `can_manage`) |
| Details sheet: add people to a group chat | `POST /chat/add-conversation-member/{conversation_id}/` `{ "user_ids" }` |
| Details sheet: remove someone (when `can_manage`) | `DELETE /chat/remove-conversation-member/{conversation_id}/{user_id}/` |
| Details sheet: mark as unread (leaves the chat) | `POST /chat/mark-unread/{conversation_id}/` `{ "message_id" }` with the last message |
| Details sheet: hide until someone writes (leaves the chat) | `PUT /chat/update-conversation-state/{conversation_id}/` `{ "is_hidden": true }` ⚠️ `is_hidden` isn't in the backend docs; the web sends it. |
| Details sheet: report (spam, harassment, inappropriate, other, plus an optional note) | `POST /chat/report/{conversation_id}/` `{ "reason", "message_id": null, "note" }` ⚠️ undocumented; the web uses it. |
| Details sheet: block or unblock the other person in a DM (block asks first) | `POST /chat/block-user/{workspace_id}/` `{ "user_id" }`, `DELETE /chat/unblock-user/{workspace_id}/{user_id}/` ⚠️ undocumented; the web uses them. |
| Details sheet: delete a DM, or leave and delete a group chat (asks first, then leaves the chat) | `DELETE /chat/delete-conversation/{conversation_id}/` ⚠️ undocumented; the web uses it. |
| Inbox: "Outside this workspace" under Recent | `GET /chat/list-external-conversations/?page_size=100`. Hidden when empty. |
| Settings › Blocked people | `GET /chat/list-blocked/{workspace_id}/` ⚠️ undocumented; the web uses it. Unblock as above, with Undo blocking again. |
| Search: Messages group | `GET /chat/search-messages/{workspace_id}/?q=…&page_size=20`; a result opens its conversation through `get-conversation`. |

**Inbox sections**, following `chat_integration.md`:

- **Pinned:** the first `is_pinned` conversation.
- **Task conversations:** `kind == task`.
- **Recent:** `dm` and `group`.
- **Groups tab:** `channel`.

**Row details:**

- **Badge:** `@` when `mention_count > 0`, otherwise the unread count.
- **Time:** the last message's time, shown as relative time.

**Realtime.** Native live sessions connect to `/ws/` with the access token in the handshake header. The service deduplicates event IDs, sends heartbeats and reconnects after transient disconnects. Chat and notification events refresh the corresponding HTTP state. Presence events refresh member and profile providers. Typing frames expire per conversation. HTTP polling remains available when the socket is offline.

**Remaining verification.** Exercise two signed-in devices against a deployed backend for presence transitions, token expiry, reconnect resync, missed-message recovery and badge counts. Exhaustive presence rendering across directory, team and project rows and retaining unsent drafts during event-driven thread refresh need verification. Audio/video calling has no documented backend contract.

**Errors:** failures show a toast or a "Try again" state with the translated network error.  Provider-level retry is off because the network layer already retries.

**Routing:** `chat` and `conversation` are on the live router allowlist in `lib/router/router_config.dart`. Live Home's Chat tab opens the Chat screen.

### Tests

[`test/modules/chat/chat_repository_test.dart`](../test/modules/chat/chat_repository_test.dart) covers:

- **Live inbox:** conversations land in the right section with the right badge.
- **Live actions:** search, start a direct message, create a group and accept a request each send the right request body.
- **Live thread:** messages come back oldest first, the newest is marked read, sending uses multipart and the ❤️ reaction toggles.

[`test/modules/chat/chat_actions_test.dart`](../test/modules/chat/chat_actions_test.dart) covers:

- **Message parsing:** reactions (every emoji), the pinned and edited flags, quotes and thread summaries.
- **Message actions:** the pin, edit and delete verbs and bodies.
- **Replies:** the `reply_to_id` and `thread_root_id` form fields, and loading thread replies.
- **Details sheet:** the pinned and files lists, the notification bodies and the conversation pin.

[`test/modules/chat/chat_manage_test.dart`](../test/modules/chat/chat_manage_test.dart) covers the conversation details and every menu request: mark unread, hide, report, block, unblock, delete, add and remove people, the block list, message search and external conversations.

[`test/modules/settings/live_blocked_people_test.dart`](../test/modules/settings/live_blocked_people_test.dart) shows the server's block list and unblocks.

[`test/modules/chat/chat_groups_test.dart`](../test/modules/chat/chat_groups_test.dart) covers:

- **Group parsing:** groups and group detail.
- **Request bodies:** creating a group or channel, joining, and managing people.
- **Linked tasks:** the conversation's linked tasks.
- **Channel replies:** the `also_send_to_channel` field.
- **Form checks:** the group and channel form validation.

### Not yet integrated

- **Groups:**
  - Linking a group to a project and setting its colour by hand aren't offered.
  - People search in the pickers shows the first 20 matches.
- **Thread paging:** a thread loads its first 50 replies.
- **External chat:** the inbox lists external conversations, but their unread total (`get-external-unread-summary`) isn't shown, and an open thread doesn't show a chat request's waiting or declined state.
- **Web extras not ported:** the Hidden filter with Show again, reporting a single message, find-in-chat, and booking a meeting from the conversation menu.
- Loading older messages when scrolling up; live threads load the latest 50.

## Individual · Clients and project sharing

| Layer | Code and responsibility |
| --- | --- |
| Presentation | `clients_screen.dart` and `client_detail_sheet.dart` show the combined directory and each client's shared projects. The access sheets open from Clients and directly from a Gig. |
| Application | `clients_controller.dart` saves space records, `client_directory.dart` combines them with collaborators and opens client chat, and `project_sharing_controller.dart` manages each project's sharing state. |
| Data | The Individual space repository handles the `clients` module. The sharing repository has a live implementation. Direct chat reuses the shared Chat repository. |

The server's people status backs the stage chips. Invited is a saved stage and
does not dispatch an invitation.

| Stage | Status written | Other statuses read as this stage |
| --- | --- | --- |
| Active | `yes` | `open`, `doing` |
| Lead | `maybe` | |
| Past | `no` | `done` |
| Invited | `invited` | |

| Operation | Endpoint |
| --- | --- |
| List clients | `GET /home/get-space/{workspace_id}/`, `clients` module |
| Add client | `POST /home/space-action/{workspace_id}/`, `action: add`, `module: clients`, `fields: {title, role?, status}` |
| Change stage | `POST /home/space-action/{workspace_id}/`, `action: status`, `module: clients`, `item`, `status` |
| List project-share clients | `GET /share/list-collaborators/{workspace_id}/`, using client-role entries with project access |
| Choose a project | `GET /project/list-projects/{workspace_id}/` with pagination |
| Open access and check permissions | `GET /share/get-access/project/{project_id}/` and `GET /people/my-context/{workspace_id}/` in parallel |
| Share and manage access | `POST /share/update-access/project/{project_id}/`, using `invite` with `role: client`, or `set_client`, `set_level`, `resend`, `remove` and `set_link` |
| Message a linked client | `POST /chat/start-dm/{workspace_id}/` with the linked `user_id` |

**Loading and writes.** The Clients tab loads space records and collaborators
independently and merges only by a linked user ID or matching email. A name
alone never links accounts. Projects and access details load when opened.
Project owners and workspace owners or admins can change sharing. Returned
access snapshots update the sheet and the open directory without reloading.
Existing users can be messaged directly using the returned thread. Pending
invites without an account cannot be messaged.

**Tests.** [Client and proposal fixtures](../test/modules/individual/clients_proposals_test.dart)
verify field mapping, status writes, the returned snapshot and failed changes.
[Project sharing fixtures](../test/modules/individual/project_sharing_test.dart)
cover identity matching, project paging, role checks, invite and access
payloads, returned snapshots, and client chat. [Widget coverage](../test/modules/individual/project_sharing_widget_test.dart)
exercises an invite and direct chat from the live Clients route.
[Time fixtures](../test/modules/individual/time_test.dart) cover billable client
selection.

**Not yet integrated**

- **Client records.** The live add form collects name, role and stage. It
  omits the documented `group` field. The directory has no control to link
  or remove a saved client record. Removing project access only revokes
  access to that project. Editing saved email and phone details requires a
  client contact update API.
- **Invites.** The Clients form invites one client email at a time; the
  Collaborators page sends several emails and the `member` role (see
  below). Setting and displaying `expires_on` and displaying `invited_at`
  are pending.
- **Client-facing access.** The app manages access to the project. Opening a
  project from a share link and the recipient's view of the shared progress,
  timeline, files, invoices and comments are pending. Mobile can change the
  link access level. The sharing API returns a token, and the contract does
  not specify a public project URL for mobile to copy.
- **Task sharing.** Clients use the project resource type. Tasks are
  shared from the Collaborators page.

## Individual · Collaborators

More → People → Collaborators opens the web's Collaborators page
(`TmsRoute.collaborators`, `/collaborators`).

| Layer | Code and responsibility |
| --- | --- |
| Presentation | `collaborators_screen.dart` has the header (Share a project or task, Invite people, and four counts that filter), search, filter chips, and the Team member and Client cards shown when nobody is there yet. `widgets/collaborator_card.dart` shows each person with Chat, Assign task, their access list, and a client's "What they see" switches. `widgets/collaborator_invite.dart` is Invite people. `widgets/collaborator_sheets.dart` holds the share picker and Assign task. `widgets/invite_email_field.dart` turns typed or pasted addresses into chips. `showShareAccess` in `project_sharing_sheet.dart` is the web's Share dialog for a project or a task. |
| Application | `collaborators_controller.dart` loads the people, sends invites, changes levels, removes access, sets what a client sees, starts a chat and assigns a task. Each change reloads the list and the Clients directory. `project_sharing_controller.dart` keys access by project or task (`ShareTarget`) and adds `inviteMembers` for the Share dialog. |
| Data | The sharing repository adds `people` and `tasks`, and `access` and `update` take the resource type. |

| Operation | Endpoint |
| --- | --- |
| List people | `GET /share/list-collaborators/{workspace_id}/`, every entry with its `access` (`entry_id`, `resource_type`, `resource_id`, `resource_name`, `level`) and `client_can` |
| Invite a team member | `POST /share/update-access/project/{project_id}/`, `{action: invite, emails, role: member, level, message?}` |
| Invite a client | The same endpoint with `role: client`, `client_can` and `level: comment` when the client may comment, otherwise `view`, as the web does |
| Change a level or remove | `POST /share/update-access/{type}/{id}/`, `set_level` or `remove` with the row's `entry_id` |
| What a client sees | `set_client` with `client_can`, sent to each item shared with the client |
| Share a project or task | `GET /project/list-projects/{workspace_id}/` and `GET /task/list-tasks/{workspace_id}/?page_size=50`, then `GET /share/get-access/{type}/{id}/` |
| Share dialog invite | `POST /share/update-access/{type}/{id}/`, `{action: invite, emails, level, message?}`, leaving out emails that already have access |
| Chat | `POST /chat/start-dm/{workspace_id}/`, then Conversation |
| Assign task | `POST /task/create-task/{workspace_id}/` assigned to the person, on the first project shared with them (otherwise standalone) |

**Rules.** Chat and Assign task stay off until the person has joined. A
client's level follows what they see, so their access rows have no level
picker. Removing access asks first.

**Tests.** [Collaborators fixtures](../test/modules/individual/collaborators_test.dart)
cover the people list, both invite payloads, input errors, level, removal
and `set_client` writes, task access URLs, and the Share dialog's invite.
[Widget coverage](../test/modules/individual/project_sharing_widget_test.dart)
opens the page, shows a client's switches and invites a team member.

**Not yet integrated**

- **Assign task** asks for a title and due date. The web opens its full New
  task form with the person and project filled in.
- **Resend** for a pending person is in each item's Share dialog, not on
  the card.
- **Copy link.** The Share dialog sets the link level but cannot copy a link,
  because the contract has no public project or task URL for mobile.
- **Grid and list views.** The phone always shows cards.

## Individual · Proposals

**Creating on mobile is paused.** New proposal (the Proposals tab's add button and the quick add) opens `showProposalsOnWeb` in `individual/presentation/widgets/web_only_sheet.dart`, which says to create proposals on the web. Existing proposals still open in the editor and move through their stages. The editor and the create endpoint below are kept for when creation returns to the app.

| Layer | Code and responsibility |
| --- | --- |
| Presentation | The Proposals tab opens an HTML editor with a formatting toolbar, attachment controls, and a four-sided PDF margin form. The shared PDF and image preview renders formatted content. |
| Application | `proposal_document_controller.dart` manages the draft, lazily loads workspace files, validates uploads, and retains the created row ID and draft if the first document write fails. |
| Data | `proposal_documents_repository.dart` selects the live implementation. The live adapter loads and saves the document and uploads device images through the shared Dio transport. |

| Operation | Endpoint |
| --- | --- |
| List proposals | `GET /home/get-space/{workspace_id}/`, `proposals` module |
| Create proposal row | `POST /home/space-action/{workspace_id}/`, `action: add`, `module: proposals`, `fields: {title, client?}` |
| Open document | `GET /home/get-proposal/{workspace_id}/{item_id}/` |
| Save document | `PUT /home/save-proposal/{workspace_id}/{item_id}/`, `{html, layout, file_ids}` |
| Choose a workspace file | `GET /file/list-files/{workspace_id}/`, through the shared Files repository |
| Check device image limits | `GET /file/upload-policy/` |
| Upload a device image | `POST /file/upload/{workspace_id}/`, multipart `file`. Bind the returned `file_id` when saving the proposal. |

**Loading and writes.** The list never fetches documents. After creating a row,
the editor saves to the new ID from the returned space. A retry within the
sheet reuses that ID. Rich documents open as editable HTML, and preview can
render headings, emphasis, underlining, strikethrough, lists, quotes,
alignment, and basic inline styles. A preview does not load remote content
from the HTML. New documents use A4 portrait and normal margins. When set,
the four custom margins are saved as millimetres in the app-owned
`layout.margin_mm` map, and the PDF exporter converts them to points.

All known attachment IDs are included when saving. App-added attachment names
and stable image URLs are recorded in the HTML so mobile can recover them
when a read omits the attachment IDs. Existing inline `/file/view/` image
references also supply their IDs. Removing an attachment unlinks it from the
proposal without deleting the workspace file.

**Tests.** [Client and proposal fixtures](../test/modules/individual/clients_proposals_test.dart)
cover lazy loading, encoding, preservation of layout and file IDs, malformed
payloads and recovery from a failed document save.
[Proposal editor fixtures](../test/modules/individual/proposal_editor_test.dart)
cover the upload request, attachment restoration and removal, HTML validation,
and multi-page PDF generation with custom margins.
[Widget tests](../test/modules/individual/proposal_editor_widget_test.dart)
exercise formatting, preview and editing margins.

**Not yet integrated**

- Sending proposals and marking them accepted have no live approval workflow.
  The buttons show localized feedback without making a request.
- Arbitrary web styling and embedded media are outside the native preview
  and export renderer. Exports list attachment names, and the saved proposal
  retains the file references.
- The standalone upload API accepts images. Other file types can be attached
  from the workspace file library. The picker inherits the current Files
  repository's 100-item limit.
- Older attachments whose IDs are omitted and that have no recoverable HTML
  references need the backend to return `file_ids` on reads.
- Editing an existing proposal's list metadata needs a space-row update API.

## Individual · Tasks, Home and More

| Layer | Code and responsibility |
| --- | --- |
| Presentation | `individual_tasks_screen.dart` hosts the shared Tasks screen with Individual navigation. Live Home opens integrated tools from its tabs and KPIs. Its Add field and quick-add menu open the appropriate task and space flows. |
| Application | `individual_home.dart` parses the Add field and delegates task creation to the shared Tasks controller. It uses the signed-in account for self-assignment and looks up project and assignee tokens on demand. |
| Data | The shared Tasks repository uses the active approved workspace ID. More reads the signed-in account and uses the approved workspace picker. |

| Operation | Endpoint |
| --- | --- |
| List tasks and tab counts | `GET /task/list-tasks/{workspace_id}/?page=1&page_size=20` and `GET /task/get-summary/{workspace_id}/` in parallel |
| Next page of a tab | `GET /task/list-tasks/{workspace_id}/?page={n}&page_size=20` only |
| Task conversation | `POST /chat/start-task-conversation/{task_id}/`, then Conversation with the returned row |
| Start a gig from Home | `POST /project/create-project/` and `create-milestone` ×3, as on the Gigs screen |
| Create task | `POST /task/create-task/{workspace_id}/` |
| Resolve quick entry targets | `GET /workspace/list-members/{workspace_id}/` for an assignee token and `GET /project/list-projects/{workspace_id}/` for a project token |

**Loading and writes.** Opening the Tasks section does not load the space
modules. The Home Add field sends a self-assigned task directly when it has
no project or assignee tokens. Ambiguous or missing matches keep the draft.
A successful self-assigned entry appears in Coming up using the returned task.
Task details and actions reuse the shared Tasks integration. Home shortcuts for
Add client opens its server-backed form; New invoice and New proposal say to use the web.

**Task conversations.** The chat button and the "Open conversation" menu item on
Task detail call `openTaskConversation` (`tasks/presentation/widgets/task_conversation.dart`).

- Live mode starts the task's own conversation with `ChatRepository.startTask`, or reuses it if it exists. The server makes the assignee, assigner, approvers and creator members.
- The returned row is selected in the chat session and Conversation opens on it.
- If the caller isn't a participant (`403`), the error shows as a toast.

**Paging.** `tasksListProvider(scope)` is an `AsyncNotifier` that loads 20 tasks a page.

- Tab counts come with page 1 only.
- When the end of the list scrolls into view, `TaskPageLoader` calls `loadMore()`. That fetches the next page and appends it, skipping duplicates.
- A failed page leaves the list as it was and shows "Couldn't load more tasks. Try again".
- Status and sort filters apply to the pages loaded so far.

**More.** More no longer has an "Account & workspaces" row in any workspace, because the web design has none. Account, with pending and rejected workspaces and email verification, still opens from the Specials home screens and from Home's error state. For Individual, More's People group has Birthdays and Collaborators, and the admin group lists Guests (`TmsRoute.members`, titled by `admin.titles.individual`).

**Home shortcuts.**
- "Start a gig" in the quick-add menu opens a template picker. It starts the gig from Home (with partial-milestone recovery) and then opens Gigs.
- "Start timer" starts the focus timer, which is saved on the phone, and opens Time showing it running.

**Tests.** [Individual Tasks fixtures](../test/modules/individual/individual_tasks_test.dart)
exercise the live section allowlist, self-assignment, project and assignee
resolution, and refusal of unmatched tokens.
[Shared Tasks fixtures](../test/modules/tasks/tasks_repository_test.dart)
cover list, detail, actions and creation.

**Not yet integrated**

- **Filters and search on task lists:** they work on the pages loaded so far. Server-side `status` or `search` filtering isn't wired into the tabs.
- **Files picker:** the task picker in Files uses the first page of My tasks (20 tasks).
- **Start timer from Home:** it bills the first active client until a different client is picked on Time, the same default as the Time screen.

## Sign-in · Welcome back

After signing in, the "Welcome back" screen (`SignInReady`) loads the day before Home opens.

- **Loading:** it watches `accountWorkspacesProvider` and, for the approved workspace, `liveHomeProvider`. That's the same data Home shows, so nothing extra is fetched.
- **While loading:** softly pulsing placeholders take the chips' place, and "Open my day" shows a spinner.
- **Chips:** for a Business workspace they show the real counts from `get-summary`: `my_tasks.due_today` ("N due today", or "Nothing due today") and `review.waiting` ("N to review"). "It's your birthday" shows when the account's birthday is today.
- **Open my day:** keeps the loaded data held while Home takes over, then closes it two frames later. Home opens directly on the loaded dashboard, with no reload and no Account page in between.
- **Load failure or no approved workspace:** the chips show only the birthday, if it's today. Home then shows its own error and retry, or the account or approval page.

**Tests:** [Live sign-in fixtures](../test/modules/authentication/live_sign_in_test.dart) wait for the day to load, check the "1 due today" chip, then open Home.

**Not yet integrated:**
- **Counts for other types:** Individual, Family and Specials workspaces don't show due or review counts here, because their dashboards have no task summary.

## Onboarding · New account on "About you"

In live mode, a new user goes from Setup straight to "About you", with no bottom sheet. Business goes there after choosing Business and naming the company. The other types go there after their Setup steps.

The profile pages are then: **About you (2 of 4) → Verify your email (3 of 4) → Birthday (4 of 4, Finish setup)**.
- **Stay in the loop is no longer part of sign-up,** because notification preferences need an approved workspace. They're set in Settings.

**About you:**
- **Kept:** the photo and colour picker, and the "What do you do here?" chips.
- **Text fields:** First name, Last name, Work email, Phone (optional), and Password with a show/hide toggle.
- **Creating the account:** Continue sends `POST /auth/signup/` with these fields and the workspace Setup held in `pendingSignupProvider`. A chosen photo is then uploaded. If the server answers `409` (the email is registered, usually by the same person's unfinished sign-up after going back or restarting), the app signs in with the entered email and password and resumes that account's setup, skipping Verify when the email is already confirmed. If that password doesn't open the account, About you stays open with “This email already has an account. Sign in to continue, or use a different email.” The backend has no endpoint to delete an unfinished account, so the app can't discard it; a resumed account keeps the workspace from the first attempt.
- **Validation:** the email must be valid and the password 8–128 characters.
- **No skipping:** Skip is hidden while creating an account.
- **New users load nothing:** opening "About you" makes no request.

**Verify your email** (`widgets/verify_email_step.dart`), built from the web design:
- **Layout:** the envelope tile, title, and "We sent a 6-digit code to …".
- **Code field:** six digits; the code autofills from the email where the phone supports it.
- **Verify and continue:** an outlined button that sends `POST /auth/verify-email/` with `{email, code}`, then refreshes the session.
- **Resend code:** `POST /auth/resend-verification/`.
- **Wrong email?:** returns to "About you" with the email editable. Continue then sends `POST /auth/request-email-change/` with the new address and the password, and comes back here showing the new address.
- **Errors:** a wrong code stays on the page with the server's message.
- **No Skip, and no Back to it:** Back from Birthday goes to "About you", and an email already confirmed isn't asked for again.
- **Already verified:** someone resuming setup whose email is already verified goes from "About you" straight to Birthday.

**After Finish setup:**
- **Business:** a new Business account goes to "You're all set", with the account's first name and the workspace's name.
  - **Summary hidden:** in live mode, the summary (tasks due, reviews, daily report) isn't shown, because a new account has nothing waiting yet.
  - **While the workspace awaits approval:**
    - the page shows the notice "<workspace> is awaiting approval. Your tasks, reviews and reports will appear here once it's approved."
    - "Go to my day" is disabled;
    - Sign out is offered.
  - **Approval:** the workspace list re-checks every 30 seconds. Once approved, the notice goes and "Go to my day" opens the dashboard.
- **Other types,** and anyone resuming setup, go straight to Home.

**Home while the workspace awaits approval:** the dashboard opens only for an approved workspace. With a pending Business workspace, Home shows "You're all set" in its waiting state, for example after reopening the app. Otherwise it shows the Account page.

**Tests:** [Ready screen fixtures](../test/modules/onboarding/business_ready_test.dart) cover the waiting state (notice, disabled button, sign out, no summary) and the button enabling once approved.

**Loading indicators:** while a request runs, sign-up buttons stay lit and show a spinner in place of their label: Setup's Continue (`DesignButton(busy:)`), the personal setup footer, About you's Continue, Finish setup and Verify and continue. They used to only grey out.

**Routing:** `profileSetup` opens before sign-in.

**Tests:**
- [Sign-up fixtures](../test/modules/onboarding/about_you_signup_test.dart) cover:
  - no request on opening;
  - the sign-up payload;
  - verifying with the code, then Birthday;
  - a wrong code;
  - resend;
  - wrong email changing the address;
  - invalid input sending nothing.
- [Profile setup widget fixtures](../test/modules/onboarding/profile_setup_test.dart) cover the full flow and the verify page.

**Not yet integrated**

- **Code after an email change:** after "Wrong email?", the server confirms the new address with a link (`confirm-email-change`). Whether a 6-digit code also works for the new address needs confirming with the backend.

## Family · Hub (errands, gate visitors, household, rewards)

One shared layer serves four features.

| Layer | Code and responsibility |
| --- | --- |
| Data | `family/data/family_space_repository.dart` with its live part. `load` returns a `FamilyHub`: the family as a `LocalWorkspace`, plus `canManage`. Actions: `addErrand`, `changeReceived`, `addReward`, `redeem`, `award`, `logVisitor` and `decideVisitor`. |
| Application | `family/application/family_space.dart` (`familySpaceProvider`) loads once and runs writes in order. Each action replaces the hub with the server's reply. It also implements `WorkspaceWriter` for the shared Errands and Visitors lists. |
| Domain | `LocalWorkspace.pointBalances`: server point balances by first name, which replace the points worked out from done records. |
| Presentation | **Rewards:** reads the hub, uses the first child with an app account, and redeems for them. The new "Add a reward" sheet (`reward_add_sheet.dart`) replaces the hint toast. **Household:** reads the hub, and Message opens a direct chat with app members (`household_message.dart`). **Errands and Visitors:** use the shared section screen. All show a loading state and a retry button. |

| Operation | Endpoint |
| --- | --- |
| Load (in parallel) | `GET /home/get-space/`, `/home/get-family/`, `/school/list-items/`, `/workspace/list-members/?status=active&page_size=100`, `/workspace/get-workspace/` and `/people/my-context/` for the workspace |
| Say an errand | `POST /home/family-action/` `{ action: add_errand, who, title, issued? }` |
| Change received | `{ action: change_received, errand_id }` |
| Add a reward | `{ action: add_reward, name, cost }` |
| Redeem | `{ action: redeem, user_id, reward_id }` |
| Give points | `{ action: award_points, user_id, amount }` |
| Visitor at the gate | `{ action: add_visitor, name }` |
| Let in / wait | `{ action: visitor, decision: allowed \| wait, visitor_id }` |

**Loading and writes.**
- The family home and members are required; the space, school, setup and role can each fail on their own.
- Each family action returns the family home, which replaces only that part before the hub is projected again. Nothing reloads.

**Projection.**
- Chores, school, rewards and the workspace name use the shared `projectLiveWorkspace`.
- **Household:** app members are listed first (owner as head, admins as co-heads, members as children), with their `userId`. Setup people without accounts follow: co-head, child, cook (`domestic_staff`), security, driver, or relative.
- **Points:** joined to people by `user_id` and keyed by first name.
- **Gate visitor:** the waiting visitor shows as a visitor at the gate, let in or waiting.
- **Errands:** read `who`, `title`, `issued` and `spent`, and count as change received when the row's `state` or `status` is closed, done or received. That's an assumption, because the docs don't show an errand row.

**Writes from the shared lists.**
- A new errand, reward or visitor uses its family action.
- "Change received" and Let in or Wait reach the server.
- Any other edit, payment or removal is refused before a request with "This change can't be saved to your workspace yet."
- Live Family Visitors opens the gate visitor list, not the guest-pass screen.

**Household in live mode.**
- The add button opens Account, because members join by invite.
- The shared-tablet PIN card is hidden, because the backend has no PIN switch.
- Message tells you when a person has no app account.

**Routing.** `errands`, `visitors`, `household` and `rewards` are in `liveWorkspaceSections` for Family.

**Tests.**
- [Family hub fixtures](../test/modules/family/family_hub_test.dart) cover:
  - the six-source load and projection;
  - errand and visitor actions;
  - refused edits;
  - redeeming and adding rewards;
  - points going to app users only.

**Not yet integrated**

- **Errand row fields and "closed" state:** need confirming with the backend.
- **Errand delivery:** errands aren't delivered to the person named. The API only creates the row.
- **Cheers:** stay on the phone. The guide suggests sending a chat message; there's no cheer endpoint.
- **Visitor history:** only the newest waiting visitor is shown, because `get-family` returns one.
- **Inviting household members:** handled by Account. There's no in-app invite form for Family.

## Family · School diary

| Layer | Code and responsibility |
| --- | --- |
| Domain | `school/data/school_items.dart`: `SchoolItem` gains `check` (`SchoolCheck` none, checked or redo), `due`, `childId`, `canMarkDone`, `canCheck` and `keyed` (reference copy as translation keys). |
| Data | `school/data/school_repository.dart` with its live part: `load` (a `SchoolDiary` of items, checks, children and head), `setDone`, `review` and `add`. |
| Application | `school_controller.dart` keeps its API: `items`, `visible`, `select`, `toggle`, `add`, `review`, plus `checks`, `reviewItem`, `loading`, `error` and `ready`. It now loads through the repository, and each action replaces only the saved item. |
| Presentation | Same layout. Child chips come from the diary. The review card shows each piece of work waiting for a check; it was one hard-coded worksheet. "Do it again" asks for an optional note. Rows show live subjects, notes and due dates as plain text. There's a loading state and a retry button. |

| Operation | Endpoint |
| --- | --- |
| Items | `GET /school/list-items/{workspace_id}/` |
| Children and head | `GET /workspace/list-members/{workspace_id}/?status=active&page_size=100` (children are `member`s; the head is the `owner`) |
| Done / reopen | `POST /school/item-action/{workspace_id}/` `{ id, action: done \| reopen }` |
| Looks good / Do it again | `POST /school/item-action/{workspace_id}/` `{ id, action: check \| redo, note? }` |
| Add | `POST /school/save-item/{workspace_id}/` `{ id: null, kind, title, child_id? }` |

**Loading and writes.** The two reads run in parallel, once. Every action returns the updated item, which replaces the row. Work leaves the review card once it's checked or sent back, and joins it when it's marked done by someone I can check for.

**Mapping.**
- **Kinds:** Homework, Test, Form, PTA, Buy, Fees and Event map to `assignment`, `test`, `form`, `pta`, `supplies`, `fees` and `event`. `report` shows as Report.
- **Groups:** Overdue (past due and not done), This week, and Later (7 or more days away).
- **Done:** `done` and `checked` both count as done.
- **Feedback:** a returned item shows the parent's `feedback` as its note.

**Permissions.**
- Tapping done on an item without `can_mark_done` sends nothing.
- The review card only lists work with `can_check`.
- An item needs a title.
- With no child chosen, an item goes to the whole family (no `child_id`).

**Routing.** `school` is in `liveWorkspaceSections` for Family.

**Tests.**
- [Live school fixtures](../test/modules/school/school_live_test.dart) cover:
  - mapping and groups;
  - children and head;
  - done and reopen moving work in and out of the checks;
  - "Do it again" with a note;
  - the add payload;
  - items I can't mark done.

**Not yet integrated**

- **Fields the add sheet doesn't ask for:** due date, subject, checker, place, time and amount. The design's sheet only has a type and a title.
- **Not in the mobile design:** editing and deleting items (`save-item` with an `id`, and the `delete` action).
- **Photo proof:** the API has no attachment field.
- **Points:** checking live work doesn't give points, because the school API has no award. Points for checked work could reuse Chores' `award_points` once agreed.
- **Children without accounts:** setup children can't be `child_id`, so they don't get chips.

## Family · Chores

| Layer | Code and responsibility |
| --- | --- |
| Domain | `chores/domain/chores_board.dart`: `ChoresBoard` (chores, household `ChorePerson`s, points by name, `canAward`) and `ChorePerson` (`userId`, `kid`, `earns`). |
| Data | `chores/data/chores_repository.dart` with its live part: `load`, `add(NewChore)`, `setStatus`, `award`, plus `choreDueDate` and `choreDueKey`. |
| Application | `chores_board.dart` (`choresBoardProvider`) loads once. Writes run in order and replace only the part the server returned. `toggleDone` and `award` return `ChoreDone`. `chores_controller.dart` keeps the filter and the add draft, and exposes `choreItemsProvider`, `choreAssigneesProvider` and `familyPointsProvider`. |
| Presentation | Same layout. The add sheet lists the real household, and the points card shows the first child who can earn. A long press starts a chore or puts it back to do. There's a loading state and a retry button. `ChoreRow` is now in `widgets/chore_row.dart`. |

| Operation | Endpoint |
| --- | --- |
| Chores (owner, `member_id`, `count` points, `due`, status) | `GET /home/get-space/{workspace_id}/` (`chores` module) |
| Points by user | `GET /home/get-family/{workspace_id}/` (`points`) |
| App-user household | `GET /workspace/list-members/{workspace_id}/?status=active&page_size=100` |
| Household people without accounts | `GET /workspace/get-workspace/{workspace_id}/` (`setup.members`) |
| Am I a parent | `GET /people/my-context/{workspace_id}/` (`role` owner or admin) |
| Add a chore | `POST /home/space-action/` `{ module: chores, action: add, fields: { title, owner, member?, due, count } }` |
| Start / back to do / done | `POST /home/space-action/` `{ module: chores, action: status, item, status: doing \| open \| done }` |
| Award points | `POST /home/family-action/` `{ action: award_points, user_id, amount }` |

**Loading and writes.**
- The five reads run in parallel, once.
- Adding or changing a chore replaces the chores from the returned space. Awarding replaces the points from the returned family payload. Nothing reloads.

**Household.**
- App members can earn points. Members who aren't owners or admins count as children, so they get 10 points by default.
- Setup people (drivers, cooks, children without accounts) can be named on a chore but can't earn. The sheet hides the points stepper and says why, and their chores are sent with `count: 0`.

**Points.**
- Ticking a chore done awards its points, following the guide's "when a parent checks the work":
  - only owners and admins award;
  - only to an app user;
  - only once per chore. Awarded chore IDs are kept on the phone (`chores.awarded.<workspace_id>`).
- Otherwise the tick saves and the toast explains: a parent gives the points, or the person needs an app account.
- A failed award leaves the chore done and offers Try again, which retries only the award.

**Due dates.**
- Today, Tomorrow and This week are sent as real dates; This week is the coming Sunday.
- Dates read back show as those labels, or as the date otherwise.

**Routing.** `chores` is in `liveWorkspaceSections` for Family.

**Tests.**
- [Chores fixtures](../test/modules/chores/chores_test.dart) cover:
  - the household join and points;
  - the add payload, with owner, member and count;
  - setup people getting no points;
  - the status move to doing;
  - a parent's single award, with no second award after reopening;
  - non-parents and non-users;
  - retrying a failed award;
  - due-date mapping.

**Not yet integrated**

- **Reopening a chore:** points already given aren't taken back, because there's no revoke action.
- **Award guard on other phones:** the once-per-chore guard is per phone. A parent on another phone could award the same chore again. A server-side flag would fix this.
- **Parents:** owner or admin stands in for "parent", because the API has no parent role.
- **Not in the mobile design:** editing, deleting and repeating chores. `space-action` has `remove` but no edit action.
- **Notes:** the design has no note field, so `note` isn't sent.

## Family · Bills

| Layer | Code and responsibility |
| --- | --- |
| Data | `bills/data/bills_repository.dart` with its live part. `load`, `add(BillDraft)` and `pay` each return the whole updated bills list. Live reads the `bills` space module through `projectLiveWorkspace`. |
| Application | `bills_list.dart` (`billsListProvider`) loads once and replaces its state with the server's reply; writes run one after another. `bills_controller.dart` keeps the summary, the filter and the payment shares, and now reads the list. `add` returns `BillAddOutcome`. |
| Presentation | `bills_screen.dart` keeps its layout and adds a loading state and a retry button. The Add bill sheet matches the web form: bill and amount (required), already paid (default 0, at most the amount), a due-date picker and a note, with inline errors. Rows show the note after the due date. Due dates from the server are formatted for the locale. |

| Operation | Endpoint |
| --- | --- |
| Bills, balances and due dates | `GET /home/get-space/{workspace_id}/` (the `bills` module: `amount`, `paid`, `due`) |
| Add a bill | `POST /home/space-action/{workspace_id}/` `{ module: bills, action: add, fields: { title, amount, paid, due?, note? } }` |
| Record a payment | `POST /home/space-action/{workspace_id}/` `{ module: bills, action: pay, item, amount }` |

**Loading and writes.**
- One `get-space` read loads the bills. The hero totals, the filters and each row's balance and status are worked out from it.
- Adding or paying replaces the list with the space the server returns, with no reload.
- Amounts are sent in naira (`"12500.00"`), like every space amount.
- A workspace other than the active live Family workspace is refused before any request.

**Live validation.**
- A new bill needs a name and an amount above zero. Otherwise the sheet says so and nothing is sent.
- The due date is optional and is sent as `YYYY-MM-DD`.

**Routing.** `bills` is in `liveWorkspaceSections` for Family, so Home's bills card opens it in live mode.

**Tests.**
- [Bills fixtures](../test/modules/bills/bills_test.dart) cover:
  - totals, balances and due dates from the space;
  - the add payload with naira and the date;
  - refused drafts sending nothing;
  - a payment settling a bill;
  - a foreign workspace being refused.

**Not yet integrated**

- **Payment method:** Transfer, Cash and Card are picked on the payment sheet but aren't sent, because `space-action pay` takes only an amount. Needs backend support.
- **Bill type:** the type (power, school, home, TV) isn't a space field, so live bills show the general bill icon.
- **Editing and deleting bills:** there's no control for this in the design. `space-action` has `remove` but no edit action.
- **Payment history:** the space returns only the total paid, so live bills have no list of individual payments.

## Family · Shopping

| Layer | Code and responsibility |
| --- | --- |
| Presentation | `shopping_screen.dart` keeps the list filters and cart and bought controls. The header plus opens the Add item sheet (`shopping_add_form.dart`) for a name and an optional note, matching the web form. Each row shows its note, quantity and category, and a delete button removes the item after a confirm dialog. |
| Application | `shopping_controller.dart` owns the filter and trims the name and note before adding. `shopping_list.dart` loads records, serializes writes and applies each server response. |
| Data | `shopping_repository.dart` selects the live implementation. The live adapter maps `where` to the store tag, `count` to quantity, `group` to category and `note` to the row note. New items are sent without a store. |

| Operation | Endpoint |
| --- | --- |
| Read list | `GET /home/get-space/{workspace_id}/`, `shopping` module |
| Add item | `POST /home/space-action/{workspace_id}/`, `action: add`, `module: shopping`, `fields: {title, note?}` |
| Remove item | `POST /home/space-action/{workspace_id}/`, `action: remove`, `module: shopping`, `item` |
| Mark to buy, in cart or bought | `POST /home/space-action/{workspace_id}/`, `action: status`, `module: shopping`, `item`, `status: open / doing / done` |

**Loading and writes.** Shopping opens from the Family Home tab. Its list
needs one space request. Each mutation supplies the next list without a
follow-up GET.

**Tests.** [Shopping fixtures](../test/modules/shopping/shopping_test.dart)
cover field mapping, status changes, quantity increment, removal, invalid
quantity, failed mutations and retry. [Shopping widget coverage](../test/modules/shopping/shopping_widget_test.dart)
exercises the details form, metadata rendering, and cancel and confirm
removal.

**Not yet integrated**

- Sending the list to chat shows a localized message in live mode.
- The space dispatcher can increase a saved item's quantity. Setting an exact
  quantity or changing a category after saving requires an update action.
- Store presence remains outside the Shopping API.

## Family · Plans

Family Plans lists plan cards and opens **New family plan** as a full screen
(`/family/plans/new?workspace=…&template=…`), matching the web form: Simple,
Intermediate or Advanced; a family template (trip, birthday, term, move,
festive) or blank; a name, an optional date and who's in. Simple is one
checklist. Intermediate groups steps in renamable stages, each step with 1–60
days and an optional owner. Advanced opens the project wizard with the template
preselected, which saves through `update-plan` like any project. In live mode
the Family route lists visible workspace projects, loads their milestones and
progress, and shows their visible project tasks in milestone and due-date order.
Project counts and progress come from the server.

- `GET /workspace/list-members/{workspace_id}/` supplies household members with
  active accounts. Steps without an owner are assigned in order across the
  selected members. The creator is the project owner, step owners join the
  project as members, and when the creator takes a step the first other person
  is the alternate reviewer.
- `POST /project/create-project/{workspace_id}/` creates the plan. Its target
  date is the chosen date, or else 30 days out (Simple) or the total of the
  step days (Intermediate). Simple creates one milestone per step via
  `POST /project/create-milestone/{project_id}/`; Intermediate creates one per
  stage. Each step becomes an assigned project task via
  `POST /task/create-task/{workspace_id}/`. Simple tasks are due on the target
  date; Intermediate tasks are due once the days of the steps before them have
  passed, capped at the target date.
- `GET /project/list-projects/{workspace_id}/`,
  `GET /project/get-project/{project_id}/` and
  `GET /task/list-tasks/{workspace_id}/` provide plan and task data. The card
  exposes start, submit, approve, complete and reopen when the task state and
  server permissions permit the action.
- Once the project ID is returned, a device-local draft is saved for the signed
  in account, backend and workspace. **Finish setting up steps** reads the
  existing milestones and tasks and fills in missing steps on the same project.

**Not yet integrated**

- The API has no distinct Family plan type. Existing Family projects appear in
  the same list.
- Setup-only household profiles need an active workspace account before they can
  be assigned. A live plan needs another selected member for task review.
- Simple and Intermediate live plans are stored as milestones and tasks, not as
  a project plan, so the Intermediate budget field isn't shown. The web writes the budget into the plan with `update-plan`; mobile would
  need to build the whole plan graph to do the same. Plan editing and task
  return with notes are outside this pass.
- Setup recovery needs the project ID. The backend has no documented
  idempotency key for initial project creation if its response is lost.

## Family · Kid Home

Live Family Home opens Kid Home for a signed-in workspace `member`, using
`GET /people/my-context/{workspace_id}/`. Owners and admins continue to open
the Family dashboard. The direct Kid Home route checks the same role in the
active approved Family workspace.

| Data or action | Endpoint |
| --- | --- |
| My chores | `GET /home/get-space/{workspace_id}/`, matching the signed-in user to `chores.items[].member_id` |
| Finish or reopen a chore | `POST /home/space-action/{workspace_id}/`, with `module: chores` and status `done` or `open` |
| My school items | `GET /school/list-items/{workspace_id}/`, matching the linked child account |
| Mark schoolwork done or resubmit after feedback | `POST /school/item-action/{workspace_id}/`, using `done` when the item allows it |
| Points and rewards | `GET /home/get-family/{workspace_id}/`. Points match the signed-in `user_id` and the catalogue shows progress toward the next reward above their balance. |

The screen reuses the Family dashboard responses and refreshes them after a
change. School items show submitted, checked and sent-back states, including
feedback. Completing a chore or school item from Kid Home leaves the balance
under the existing Family awards flow.

**Not yet integrated**

- The shared-tablet PIN, parent switch, school-arrival shortcut and photo proof
  are hidden in live mode. The backend has no matching flows.
- Children need their own active accounts and linked assignments. Setup-only
  profiles, name-only chores and unassigned school items don’t appear in Kid Home.
- Rewards are visible in Kid Home. Awarding points and redeeming rewards stay in
  the parent’s Family tools.

## Family · Home and quick add

Family owners and admins use the live Family Home. It reuses the workspace
dashboard payloads and loads active members for point balances and
assignment. Members continue to see their own Kid Home.

**Home actions.** Needs you shows the current gate visitor, school items the
parent can check, unpaid bills due today or earlier, overdue chores and open
shopping. The visitor buttons send the visitor ID and decision. Looks good
checks the school item. Pay opens the Bills payment form and records the
selected amount. Chore and shopping rows link to their screens. Upcoming
shows open school items and unpaid bills due in the next seven days.

The points panel joins balances to member IDs and links to the rewards board.
Give points calls the Family award action for the selected active account.
Errands show cash issued and link to the Family change-received action while
there is outstanding change. Home refreshes from the backend after each
successful write.

| Quick add | Endpoint |
| --- | --- |
| Chore | `POST /home/space-action/{workspace_id}/` with module `chores`, owner, optional linked member, due date and points |
| Cash errand | `POST /home/family-action/{workspace_id}/` with `add_errand`, who, title and optional cash issued |
| Bill | `POST /home/space-action/{workspace_id}/` with module `bills`, title, amount and optional due date |
| Shopping | `POST /home/space-action/{workspace_id}/` with module `shopping`, title and optional store, quantity and category |
| School item | `POST /school/save-item/{workspace_id}/` with kind, title and optional linked child |
| General task | `POST /task/create-task/{workspace_id}/`, a confidential standalone task assigned to one active account |

Chores and errands can use a setup-only household member's name. School item
assignees and general task assignees must have active accounts. When no school
assignee is chosen, the diary item is for the whole family. New plan opens the
Family Plans templates. The Tasks tab opens the shared task list. A new
general task is due in three days when the form has no due date.

**Not yet integrated**

- Voice transcription, shopping-list links on errands, repeats, reminders
  and school photo proof are hidden in live quick add.
- Saving an errand records it with the household. The API has no delivery
  action for the person named on the errand.

## Specials · Committee meetings and action items

Approved Committee workspaces load meetings, action items and minutes from
`GET /home/get-space/{workspace_id}/`. Home follows the prototype:

- the term countdown, date and member count from the space `headline`;
- the next meeting, open action items, posted minutes and the newest
  decision poll's leading option;
- today's summaries from `GET /routine/list-summaries/{workspace_id}/`.

The header, bottom navigation and More groups match the other Specials. More
lists Meetings, Action items, Minutes and Decisions, then the web sidebar's
Work and People tools. Quick add has the prototype's six actions: Schedule
meeting, Action item, Take minutes, Put to a vote, Message and New task. On
the committee screen each action also switches to its tab. The Overview tab
returns to Home.

| Operation | Request to `POST /home/space-action/{workspace_id}/` |
| --- | --- |
| Schedule a meeting | `module: meetings`, `action: add`, with `title` and `date`, plus optional `time`, `where`, `lead` (the chair, as the web's schedule dialog names it) and `note` (the agenda) |
| Add an action item | `module: actions`, `action: add`, with `title`, plus optional `owner` (the member's user ID from `GET /workspace/list-members/{workspace_id}/?status=active`), `due` and `note` |
| Change an action's stage | `module: actions`, `action: status`, with the item ID and status `open`, `doing` or `done` |
| Remove an item | `action: remove`, with the module and item ID after confirmation |

As on the web, meetings are split into upcoming and past. Upcoming meetings
on today or tomorrow carry a "Soon" pill. An agenda of short lines shows as
tags. Action items show the owner's name, resolved from the member list.

The app uses the returned Space snapshot to update the list and refreshes
Home after a successful write. Failed form saves retain the draft. The title
and meeting date are validated before writing.

**Not yet integrated**

- Per-meeting RSVP. The Space API has no per-meeting RSVP model.
- Marking a meeting as held. The web's schedule module splits meetings by
  date and offers no held status, so the app no longer sends one.
- Notifying an action item's owner. Assignment is stored on the Space item
  only.

## Specials · Committee minutes and decisions

| Operation | Request |
| --- | --- |
| Post minutes | `POST /home/space-action/{workspace_id}/`, `module: minutes`, `action: add`, with the text in `fields.title` |
| Turn minutes into action items | one `module: actions` add per line that gives someone a job ("Chinwe to get quotes"), with `owner` set to the member whose first name matches, or the name as written |
| Remove minutes | `module: minutes`, `action: remove`, with the item ID after confirmation |
| Decisions | the Poll API (`/poll/list-polls/`, `create-poll`, `vote-poll`, `close-poll`, `delete-poll`), as the web's Space page renders poll modules with the polls board |

Take minutes posts the minutes only. Each posted entry offers to turn its
job lines into action items, and skips jobs already on the list. Minutes
show the posting date and the "read by N of M" bar when the server supplies
`read` and `of`. Home's decision figure follows the newest poll, and a poll
change refreshes Home.

**Not yet integrated**

- Editing posted minutes and recording a read receipt. The minutes module
  documents posting, reading and removal only.
- The Space `decisions` module's own `vote` action. The web uses the Poll API
  instead, and so does the app.

## Specials · Club Home, sessions and attendance

Approved Club workspaces load sessions, fees, attendance and notices from
`GET /home/get-space/{workspace_id}/`. Home follows the prototype:

- the season countdown, date and member count from the space `headline`;
- the next upcoming session, fees collected against the total with the number
  still owing, who is marked Present out of the attendance list, and the
  notice count with the newest notice;
- today's summaries from `GET /routine/list-summaries/{workspace_id}/`, worded
  for the club's officials.

The header (bell, search, profile on the logo), bottom navigation and More
groups match the other Specials. More lists Sessions, Fees, Attendance and
Notices, then the web sidebar's Work and People tools. Quick add has the
prototype's six actions: Take attendance, Record a fee, Add session, Post
notice, Message and New task. Take attendance opens the Attendance tab, and
on the club screen every action also switches to its tab. The Overview tab
returns to Home.

| Operation | Request to `POST /home/space-action/{workspace_id}/` |
| --- | --- |
| Add a session | `module: sessions`, `action: add`, with `title` and `date`, plus optional `time`, `where`, `lead` (the coach or captain, as the web labels it) and `note` |
| Add a person to attendance | `module: attendance`, `action: add`, with the name in `title`, plus optional `role` (position) and `group` (session) |
| Mark Present, Maybe or Absent | `module: attendance`, `action: status`, with the row ID in `item` and `status` set to `yes`, `maybe` or `no` |
| Remove a session, person, fee or notice | `action: remove`, with the module and item ID after confirmation |

Sessions use the shared Specials schedule form and list: upcoming and past,
with a "Soon" pill on today and tomorrow. Attendance shows Present, Maybe and
Absent totals, each person's position and session, and a search box once the
list grows past four people. Adding a name creates an attendance record only;
workspace membership is managed separately.

The app uses the returned Space snapshot and refreshes Home after each
successful write. Failed saves keep the draft.

**Not yet integrated**

- Per-session RSVP and attendance history. The Space API stores one status
  per attendance row at the club level.
- The web's "Invited" mark. The app shows invited people as unmarked and does
  not send that status.
- Marking a session as held. The web splits sessions by date and offers no
  held status, so the app no longer sends one.

## Specials · Club fees and payments

The Fees tab, Home's fees figure and Quick add's **Record a fee** use the
Club Space snapshot. Collection totals sum the assessed fees and the paid
amounts.

| Operation | Request to `POST /home/space-action/{workspace_id}/` |
| --- | --- |
| Add a member fee | `module: fees`, `action: add`, one request per picked member, with `title` (the member's name), `member` (the user ID from `GET /workspace/list-members/{workspace_id}/?status=active`), `amount`, plus optional `paid`, `due` and `note` |
| Record payment | `module: fees`, `action: pay`, with `item` (fee row ID) and `amount` |

The member picker allows several members at once, as on the web. The app
validates the fee, rejects a paid amount above it, and skips duplicate
members. The prototype's Record-a-fee shortcut opens this add-fee sheet;
payments against an existing fee are recorded from its row.

The app stores amounts in kobo and sends decimal naira strings. Recording all
or half of the outstanding balance updates the fee's paid amount. The contract
stores an aggregate paid amount and has no payment method or transaction
history fields. The app reads the current balance before recording a payment
and refreshes the list and Home after a payment attempt fails. The server
contract has no idempotency key or conditional balance field, so clients
should check the refreshed balance before trying again.

## Specials · Club notices

Notices list newest first with the posting time and the read-by bar when the
server supplies `read` and `of`. The tab composer and Quick add post through
`POST /home/space-action/{workspace_id}/` with `module: notices`,
`action: add` and the message in `fields.title`. Removing a notice sends
`action: remove` after confirmation. Failed posts keep the draft.

**Not yet integrated**

- Editing notices and recording read receipts. The notices module documents
  posting, reading and removal only.

## Specials · Alumni dues and payments

Alumni Home, Dues & pledges and Quick add's **Record dues** action use the
`dues` module from `GET /home/get-space/{workspace_id}/`. Home and the ledger
use the module target when supplied and otherwise sum the dues amounts.

**Add pledge** follows the web form: one or more workspace members (from
`GET /workspace/list-members/{workspace_id}/?status=active`), the amount
pledged, what's already paid, an optional due date and a note. Each picked
member gets their own row, written one after another; if a multi-member save
fails part-way, the ledger reloads so the rows already written show.

| Operation | Request to `POST /home/space-action/{workspace_id}/` |
| --- | --- |
| Add a pledge | `module: dues`, `action: add`, with `fields.title` (member name), `fields.member` (user ID), `fields.amount`, `fields.paid`, and optional `fields.due` (`yyyy-MM-dd`) and `fields.note` |
| Record a payment | `module: dues`, `action: pay`, with the row ID in `item` and the payment in `amount` |
| Remove a pledge | `module: dues`, `action: remove`, with the row ID in `item` after confirmation |

Amounts are stored in kobo in the app and sent as decimal naira strings. What's
already paid can't exceed the pledge. Rows show "Due {date} · note", in red
once overdue. The ledger records full or half payments against the
outstanding balance. The API stores the aggregate paid amount. Payment methods
and transaction history need separate backend support. Before a payment or
removal, the app checks the current row. A failed request refreshes the
balance before the user can retry. Successful writes update the ledger and
refresh Home.

**Differs from the web**

- The web sends a comma-separated `members` list on one `add`; the app sends
  the documented single `member` per row instead.

## Specials · Alumni notices and polls

The live Alumni screen has Dues, Poll and Notices tabs. Home shows the dues and
poll cards, and Quick add offers **Record dues**, **New poll** and **Post
notice**.

| Operation | Request |
| --- | --- |
| Post a notice | `POST /home/space-action/{workspace_id}/`, `module: notices`, `action: add`, with the text in `fields.title` |
| Remove a notice | `POST /home/space-action/{workspace_id}/`, `module: notices`, `action: remove`, with `item` after confirmation |
| List polls | `GET /poll/list-polls/{workspace_id}/` |
| Create a poll | `POST /poll/create-poll/{workspace_id}/` with `question`, `options[]`, `multiple`, `conversation_id` (group or channel, optional) and `closes_on` (`yyyy-MM-dd`, optional) |
| Vote or change a vote | `POST /poll/vote-poll/{poll_id}/` with `option_ids[]` |
| Close or reopen | `POST /poll/close-poll/{poll_id}/` (owner) |
| Delete | `DELETE /poll/delete-poll/{poll_id}/` (owner, after confirmation); an empty 204 counts as success |

Polls now use the workspace Poll API, as the web Poll page does, instead of the
Space `poll` module. The shared board (`lib/modules/polls/`) has All, Needs my
vote and Mine filters, multiple choice, share-to-chat, a closing date,
turnout, hidden results (`votes: null`) and the owner's response list. A poll
needs a question of at least three characters and 2–10 distinct options.
Home's Alumni poll card reads the newest `/poll/` poll. Notices show read
counts when the server supplies `read` and `of`.

**Not yet integrated**

- The web Overview still reads the Space `poll` module, so a class poll
  started on the web Overview before this change doesn't appear on mobile.

## Specials · Alumni committees and directory

The live Alumni screen adds Committees and Directory tabs, and Home shows the
committee and classmate counts. **Add classmate** (Quick add and the
Directory tab) opens the workspace's **Add users** sheet, the same one as Exco
& roles: one person, several at once, a CSV file or the signup link. It sends
`POST /workspace/invite-member/{workspace_id}/` with `email`, `role`, and
optional `first_name`, `last_name` and `job_title`. Only owners and admins
(`GET /workspace/my-role/{workspace_id}/`) see it.

The `committees` board is parsed separately from the shared projection so
cards keep their column. Cards come from each column's `items` in order, which
is the index `remove_card` uses. When a column omits `items`, the module rows
with a matching `column_id` are used. Leads and members are workspace user IDs
from `GET /workspace/list-members/{workspace_id}/?status=active` and show as
names. The lead, committee members and pledge members are picked with the
shared `TmsMemberPicker`, a searchable sheet like the web's `MemberPicker`,
which shows each member's `job_title` (or email) under their name.

| Operation | Request to `POST /home/space-action/{workspace_id}/` |
| --- | --- |
| Add a committee | `module: committees`, `action: add`, with `fields.title`, optional `fields.lead` (user ID) and `fields.members` (comma-separated user IDs), as the web sends |
| Add a to-do | `module: committees`, `action: add`, with `fields.title` and `fields.column` (the committee **name**, as the web sends) |
| Set lead and members | `module: committees`, `action: members`, with `column`, `lead` (user ID or null) and `user_ids`; the lead is always included |
| Remove a card | `module: committees`, `action: remove_card`, with `column` and the card's zero-based `index` |
| Remove a committee | `module: committees`, `action: remove_column`, with `column` after confirmation |
| Set activity | `module: directory`, `action: status`, with `item` and `yes` (active), `maybe` (occasional) or `no` (inactive) |
| Remove a classmate | `module: directory`, `action: remove`, with `item` after confirmation |

If the server's new committee lacks the lead or members that were sent, the
app follows up with the `members` action. Before each board or directory
change, the app reloads the space and confirms the committee, card or
classmate is unchanged. A card is removed only if the same title is still at
its index, so a reordered column never loses the wrong card. A failed change
refreshes the screen. The directory counts Active, Occasional, Inactive and
Invited separately; an `invited` or `pending` row is Invited and a missing
status counts as Active.

**Not yet integrated**

- The `fields.column` and committee `lead`/`members` fields follow the web
  client; the Space docs don't name them yet.
- Ticking a card done. Board cards have no documented status.
- Listing invited members in the Directory. The Directory reads the Space
  `directory` module, and the docs don't say whether an invite adds a row
  there, so a new invitee shows under Exco & roles but may not appear in the
  Directory until the backend links the two.

## Specials · Estate Home, levies, issues, notices and poll

**Home.** Live Estate Home has the standard workspace bar (Home, My tasks,
Chat, Review, More), search in the header and the profile on the logo and
name, as Alumni and Church do. The overview follows the prototype:

- The hero reads `headline` from `GET /home/get-space/{workspace_id}/`: its
  title, a countdown when `headline.date` is today or later, the date and
  `headline.members` as residents.
- Levies: collected against the `levies` target (or the sum of levies), and
  how many still owe.
- Gate passes today and soon: open passes (expected, waiting, admitted, on
  hold, inside) dated today or later from
  `GET /visitor/list-passes/{workspace_id}/`. Home shows `–` until it loads.
- Facility issues open, and the newest poll's leading option and question
  from `GET /poll/list-polls/{workspace_id}/` (now loaded for Estate Home).
- "N of M exco sent today’s summary" from `GET /routine/list-summaries/` with
  `days: 1`, which Home already loads; faces and the blockers count come from
  the Reports team view. The card hides when nobody has a routine. Church
  ("N of M workers…") and Alumni ("N of M sent…") Home use the same live
  card; `live_church_home_test.dart` and `live_alumni_dues_test.dart` check
  it.

**Quick add** offers the prototype's six actions: New task (the task
composer), New poll (the Poll API sheet), Post notice, Record levy, Report
an issue and New gate pass.

**More** follows the web sidebar: ESTATE (Levies, Gate passes, Facility
issues, Notices, Poll), WORK (Estate projects, Shift attendance, My
calendar, Journal, Reports, Performance, Files) and PEOPLE (Birthdays,
Visitors, Residents), then the admin tools. Estate projects, Shift
attendance and Residents are the estate's words for projects, attendance and
teams. Estate projects keep the standard project wizard, as on the web.

**Estate screen.** Levies, Facility issues and Notices read
`GET /home/get-space/{workspace_id}/`; Gate passes use the Visitor API (below)
and Poll uses the shared Poll board (`/poll/`), so both show even when the
space fails to load. The screen keeps Home's header and bar.

| Operation | Request to `POST /home/space-action/{workspace_id}/` |
| --- | --- |
| Add a levy | `module: levies`, `action: add`, once per picked resident, with `fields.title` (their name), `fields.member` (their user id), `fields.amount`, `fields.paid` (default 0) and, when set, `fields.due` (`YYYY-MM-DD`) and `fields.note` |
| Record a payment | `module: levies`, `action: pay`, with `item` and `amount` |
| Remove a levy | `module: levies`, `action: remove`, with `item` after confirmation |
| Report an issue | `module: issues`, `action: add`, with `fields.title` and, when set, `fields.owner` (the assignee's user id, as the web sends it), `fields.due` and `fields.note` |
| Move an issue | `module: issues`, `action: status`, with `item` and `open` (reported), `doing` (being fixed) or `done` (fixed) |
| Remove an issue | `module: issues`, `action: remove`, with `item` after confirmation |
| Post a notice | `module: notices`, `action: add`, with the text in `fields.title` |
| Remove a notice | `module: notices`, `action: remove`, with `item` after confirmation |

The levy form matches the web's: House / flat (a searchable picker of active
members from `GET /workspace/list-members/{workspace_id}/?status=active`),
Levy (₦), Already paid (₦), a due date and a note. The issue form asks
What's wrong?, Assigned to (one member), a due date and a note. Issue rows
show "Assigned to: name" (the owner id resolved against the member list) and
the due date, in red once an open issue is late.

Amounts are stored in kobo and sent as decimal naira strings. What's already
paid can't be negative or more than the levy. Before a payment, a stage
change or a removal, the app reloads the space and confirms the row is
unchanged; a payment also requires the same paid amount and a value within
the outstanding balance. A refused or failed change refreshes the screen.

**Verification**

- [`test/modules/estate/live_estate_test.dart`](../test/modules/estate/live_estate_test.dart)
  checks the member list, a levy per resident with paid, due and note, levy
  removal, a payment against a changed balance, an issue with its owner,
  due date and note through every stage, and posting and removing notices.
- [`test/modules/estate/live_estate_home_test.dart`](../test/modules/estate/live_estate_home_test.dart)
  checks Home's hero, the four figures (including three open passes and the
  Poll API poll), "3 of 6 exco sent today’s summary", the bar and header,
  all six quick-add actions, reporting an assigned issue from Quick add, a
  levy for a picked resident, removals with confirmation, and the More
  labels.
- Not yet run against the live backend or on a device.

**Not yet integrated**

- Payment methods and payment history, which the money module doesn't store.
- A levy `members` field. The web sends picked residents comma-joined in
  `fields.members`; the app follows the documented `fields.member` with one
  row each, as Alumni dues do.

## Specials · Estate gate passes

The Estate **Gate passes** tab and Quick add's **New gate pass** use the
Visitor API through the shared `VisitorsRepository`. The tab polls every
8 seconds.

**Role.** On load the app asks for `GET /visitor/list-passes/{workspace_id}/?scope=desk`.
If that succeeds the user works the gate desk (owner, admin, security or
reception) and sees every pass for today. A 403 means a resident, who sees
`scope=mine` instead. Per-pass `can_answer` and `can_desk` decide which
buttons show; the server still checks every step.

| Screen action | Request |
| --- | --- |
| Desk picker (Estate office, Block A, Block B) | `GET /visitor/list-desks/{workspace_id}/` |
| New gate pass (resident) | `POST /visitor/create-pass/{workspace_id}/` with `guest_name`, `party_size`, `purpose`, `desk_id`, `valid_on` (today or tomorrow) and `arrived: false`; the sheet then shows the code to copy |
| Walk-in (gate desk) | The same request with `arrived: true` and today's date |
| Find a code (gate desk) | `GET /visitor/find-pass/{workspace_id}/?code=` |
| Come in / Wait 10 min / Not today | `pass-action` with `admit`, `hold` (`minutes: 10`) or `decline` |
| Arrived / Ask again / Gone in / Left / Cancel pass | `pass-action` with `arrive`, `ping`, `inside`, `leave` or `cancel` |

Buttons follow the documented status rules: Arrived for an expected pass due
today; Ask again for a held guest; Gone in from waiting, admitted or held;
Left once inside; Cancel while expected. A refusal (403, 404 or 409) shows the
server's `detail` sentence word for word. The guest name must be 2 to 80
characters and a pass covers 1 to 50 people.

The Business Visitors screen uses the same repository; its requests are
unchanged.

**Verification**

- [`test/modules/estate/live_estate_gate_test.dart`](../test/modules/estate/live_estate_gate_test.dart)
  runs both roles against a fixture server that enforces the documented
  permissions: a resident invites to Block A, is refused walk-ins and code
  lookup with the server's sentence, and answers an arrived guest; the gate
  desk finds a code in any case, records arrival, sends a walk-in inside and
  lets a guest out. A UI test looks up a code and records an arrival.
- Not yet run against the live backend with real resident and gate-desk
  accounts, or on a device.

**Not yet integrated**

- QR codes for estate passes,
  and desk set-up (`save-desk`, `delete-desk`) for admins.

## Specials · Church services, rosters and attendance

Approved Church workspaces open a live Services tab backed by the dedicated
Church API: `GET /church/get-church/{workspace_id}/` and
`POST /church/action/{workspace_id}/`, which returns the full payload after
every action. Home keeps reading the same payload for its cards.

| Screen action | `POST /church/action/{workspace_id}/` |
| --- | --- |
| Add or edit a service | `action: save_service`, `service: {id?, title, date, time?, venue?, minister?, theme?, scripture?}` |
| Remove a service | `action: delete_service`, `id`, after confirmation |
| Who's serving | `action: set_roster`, `id`, `roster: [{role, person_id}]` for members or `[{role, name}]` for people without an account |
| Record attendance | `action: record_attendance`, `id`, `attendance: {men, women, children, online, first_timers}` |

`can_manage` (workspace owners and admins) shows **+ Add service** and each
service's options menu (edit, who's serving, remove). Other members see the
services, roster and trend without those tools; the server refuses their
writes with 403. Roster members are chosen from
`GET /workspace/list-members/{workspace_id}/?status=active` and shown by name.

The attendance sheet records men, women, children and online, each typed or
stepped, plus a first-timers count that is sent as `first_timers` and kept
out of the total. Head counts must be 0 to 100,000; a time must be 24-hour
`HH:mm`. The service hero offers **Record attendance** only on the day of the
service and only to managers; earlier services are listed under **Past
services** with their counts. Quick add's Record attendance opens the latest
service on or before today, or explains that there is none and opens
Services.

Before editing, rostering, recording attendance or removing, the app reloads
the payload and confirms the service still exists; a removal also requires
the same title. A refused or failed change refreshes the list.

**Assumed response shape.** The Church docs show `services: []` without an
item example. The app reads each service with the field names of the
`save_service`, `set_roster` and `record_attendance` payloads: `id`, `title`,
`date`, `time`, `venue`, `minister`, `theme`, `scripture`, `roster[]` with
`role`, `person_id` and `name`, and `attendance` with the five counts. Confirm
this against the live backend; services without an `id`, `title` or `date`
are skipped.

**Verification**

- [`test/modules/church/live_church_services_test.dart`](../test/modules/church/live_church_services_test.dart)
  parses services in date and time order with rosters and attendance, runs
  the manager flow (validation, save, roster, attendance, stale delete), and
  checks a member without `can_manage` is refused. UI tests cover the manager
  and member views.
- The "Who's serving" tiles were taller than their grid cells with real names
  (an overflow on a 390-point-wide screen). They now have more height.
- Not yet run against the live backend with a manager, a unit leader and an
  ordinary member, or on a device.

**Not yet integrated**

- Nothing for services. Church-wide notices now use the space API; see
  [Church Home, quick add, notices and More](#specials--church-home-quick-add-notices-and-more).

## Specials · Church funds, giving and pledges

The live Church screen adds a **Giving** tab from the same Church payload:
`funds`, `giving` and `pledges`. Totals, fund progress and recent gifts use
the existing design; a footer lists pledges for everyone and, for managers,
pledge and fund tools.

| Screen action | `POST /church/action/{workspace_id}/` |
| --- | --- |
| Record giving | `action: record_giving`, `giving: {fund_id, amount, method, date, member_id?, name?, note?}`; the form picks a fund, method (`transfer`, `cash`, `pos`, `card`), date, and either a member from the directory or a typed name; with neither the gift is anonymous |
| Add or edit a fund | `action: save_fund`, `id?`, `name`, `kind`, `target?`, `description?`, `deadline?`; the form offers the web's kinds (`project`, `welfare`, `missions`, `funeral`, `wedding`, `event`, `other`), and built-in funds keep their kind |
| Remove a fund | `action: delete_fund`, `id`, after confirmation; hidden for built-in funds |
| Add a pledge | `action: add_pledge`, `fund_id`, `member_ids` (picked from the directory), `name`, `amount`, `due?` |
| Record a pledge payment | `action: pay_pledge`, `id`, `amount` (the outstanding balance) |

**Amounts.** The app stores kobo and sends naira as JSON numbers, matching
the docs' example (`"amount": 50000`): whole naira as integers, otherwise two
decimal places (`2500.5`). Received amounts are read as naira.

**Kinds.** The API's built-in `tithe` and `offering` kinds are counted as the
Giving tab's Tithes and Offerings totals.

**Checks.** A gift needs an amount above zero, a known fund and a method of
`transfer`, `cash`, `pos` or `card`; live mode no longer falls back to a default
amount when the field is empty. Tithes and Offerings (`builtin`) can't be
removed. Before editing or removing a fund, adding a pledge or recording a
pledge payment, the app reloads the payload and confirms the fund or pledge
is unchanged; a payment also needs the same paid amount and can't exceed the
balance.

**Assumed response shape.** As with services, the docs show `giving` and
`pledges` without item examples. Gifts are read with `id`, `fund_id`,
`amount`, `method`, `date` (or `created_at`), `member_id`, `name` and `note`
(a gift with only `member_id` is named from the directory); funds with `id`,
`name`, `kind`, `target`, `description`, `deadline` and `builtin`; pledges
with `id`,
`fund_id`, `name`, `amount`, `paid`, `due` and `member_ids`. Confirm against
the live backend.

**Verification**

- [`test/modules/church/live_church_giving_test.dart`](../test/modules/church/live_church_giving_test.dart)
  covers parsing and kind totals, the manager flow (gift validation and
  payloads, new and edited funds, built-in and stale fund removal, pledge
  validation, stale and full pledge payments) and a member's refusal, with UI
  tests for both roles.
- The Giving total cards had a fixed 48-point height; on a 390-point-wide
  screen their labels wrapped and overflowed. Labels now stay on one line and
  the cards size to their content.

**Not yet integrated**

- Removing a recorded gift (`delete_giving`): there is no remove action on a
  gift yet.
- Linking a gift to a service (`service_id`).
- "This month" totals are computed from the gifts' dates in the app; the
  payload carries no monthly figure.

## Specials · Church units, prayer and first-timers

The live Church screen adds **Units**, **Prayer requests** and
**First-timers** from the same payload (`units`, `prayers`, `first_timers`).
The designed Prayer and First-timers tabs call `ChurchController`, which
routes their actions to the Church API.

| Screen action | `POST /church/action/{workspace_id}/` | Who |
| --- | --- | --- |
| Add or edit a unit | `save_unit` with `id?`, `name`, `icon?`, `description?`, `meets?` | Managers |
| Remove a unit | `delete_unit`, `id`, after confirmation | Managers |
| Members & leader | `unit_members`, `id`, `leader_id`, `member_ids` (the leader is always included) | Managers |
| Post or remove a unit notice | `unit_notice` (`id`, `text`, `urgent`) / `remove_unit_notice` (`id`, `notice_id`) | Managers and the unit's leader |
| Add or remove a duty | `add_duty` (`id`, `date`, `duty`, `person_id?`) / `remove_duty` (`id`, `duty_id`) | Managers and the unit's leader |
| Share a prayer request | `add_prayer`, `text`, `private` ("Only the pastors"), `anonymous` ("Don't show my name"), `name` unless anonymous | Any member |
| I'll pray / Praying | `pray`, `id` (toggles) | Any member |
| Mark answered | `answer_prayer`, `id`, `testimony?`; offered to managers and the request's author | The server decides |
| Add a first-timer | `add_first_timer`, `first_timer: {name, phone?, email?, came_with?, first_visit, interest?}`; `first_visit` defaults to today | The server decides |
| Move a first-timer on | `first_timer_stage`, `id`, `stage` (`new`, `contacted`, `visited`, `class`, `member`), from the row or the details stepper, then `first_timer_assign` with my user ID if nobody is following up | The server decides |
| Choose who follows up | `first_timer_assign`, `id`, `user_id` picked from the directory | The server decides |
| Add a follow-up note | `first_timer_note`, `id`, `text` | The server decides |

**Roles.** `can_manage` shows unit set-up. A unit whose `leader_id` is my
user ID shows that unit's notice and duty tools to me, and the card says "You
lead"; units I belong to say "You serve here". Everyone else sees units
read-only. The server enforces each rule; a refusal shows a toast.

**Private prayers.** The app shows exactly the prayers the server returns.
Per the docs, private requests are omitted unless the caller is an admin or
the author; the private badge shows on those that are returned.

**Prayer filters.** The tab filters Open, Answered and Mine. "Mine" and
"Praying" come from the web's fields: `by_id` is the author and `prayed_by`
the list of user IDs praying, matched against the signed-in user.

**First-timer stages.** The API's `contacted` stage shows as "Called". The
tab filters by stage; a row opens details with the stage stepper, call,
WhatsApp and email links (opened through `BrowserService`), the follow-up
picker and the notes timeline.

**Assumed response shapes.** The docs give no item examples. Units are read
with `id`, `name`, `description`, `meets`, `leader_id`, `member_ids`,
`notices[]` (`id`, `text`, `urgent`, `at`) and `duties[]` (`id`, `date`,
`duty`, `person_id`). Prayers with `id`, `text`, `name`, `private`,
`anonymous`, `by_id`, `prayed_by` (a list; `praying` as a count or list is
also read), `i_pray`/`prayed`, `answered` or `answered_at`, `testimony` and
`created_at`. First-timers with `id`, `name`, `phone`, `email`, `came_with`,
`first_visit`, `stage`, `follow_up_id`, `interest` and `notes[]` (`at`,
`text`, `by_id`). Units also read `icon`. Confirm against the live backend.

**Verification**

- [`test/modules/church/live_church_care_test.dart`](../test/modules/church/live_church_care_test.dart)
  runs a manager, a unit leader and an ordinary member against a fixture
  server that enforces the documented rules: the member shares a private
  prayer, prays, moves a first-timer on and adds one, and is refused unit
  notices; the leader posts notices and duties to their own unit and is
  refused another unit and member changes; the manager sets up units, keeps
  the leader a member and is stopped by a stale removal. UI tests check each
  role's unit tools and that a private request is visible only to the
  manager.
- Layout: on a 390-point-wide screen the Praying/Answered chips, the prayer
  card actions and long chip labels overflowed. The chip and action rows now
  wrap, and `KitChip` labels shorten with an ellipsis when space is tight.
- Not yet run against the live backend with real manager, unit-leader and
  member accounts, or on a device.

**Not yet integrated**

- Unit chat links (`set_unit_chat`).

## Specials · Church Home, quick add, notices and More

Live Church Home now has the standard workspace bottom bar (Home,
Assignments, Chat, Review, More) and a quick-add button, as the other
workspaces do. The overview reads the Church payload directly
(`churchLiveViewProvider`), so attendance, prayer status and first-timer
stages are no longer lost in the generic projection.

**Quick add** offers the prototype's six actions: New assignment (the task
composer), Post notice, Prayer request, and, for managers only, Add
first-timer, Record giving and Record attendance.

**Notices.** The Church API has no church-wide notices, so the Notices tab
uses the space module, as Club and Alumni do:

| Screen action | Request |
| --- | --- |
| Load | `GET /home/get-space/{workspace_id}/`, module `notices`, newest first |
| Post | `POST /home/space-action/{workspace_id}/` `{module: 'notices', action: 'add', fields: {title}}`; at least two characters |
| Remove | `{module: 'notices', action: 'remove', item}`, after confirmation |

The Home section list includes Notices for Church.

**More** follows the web sidebar: CHURCH (Services, Giving, Units, Prayer
requests, First-timers, Notices), WORK (Programmes, Service check-in, My
calendar, Journal, Reports, Performance, Files) and PEOPLE (Birthdays,
Visitors, Members & units), then the admin tools. Programmes, Service
check-in and Members & units are the church's words for projects, attendance
and teams.

**Programmes.** As on the web, a church's Programmes page has no health
filters and opens with "Start a programme": the eight church templates
(Harvest thanksgiving, Crusade or outreach, Youth camp, Church anniversary,
Building project, Carol service, Convention or conference, Welfare drive).
A card, or **+**, opens **New programme**: the New gig form with the
church's wording and templates (template chips or Blank, name, what it's
for, start and end dates, workers, stages and tasks with days and
milestones). It replaces the project wizard for Church. Creating it calls
`POST /project/create-project/{workspace_id}/` with `approval_policy: pm`,
then `PUT /project/update-plan/{project_id}/` with the plan (the end date
dates the last milestone), and opens the programme's page. Unlike a gig, no
separate milestone rows are added, as on the web.

**Verification**

- [`test/modules/church/live_church_home_test.dart`](../test/modules/church/live_church_home_test.dart)
  opens live Church Home as a manager and as a member, checks the bottom bar,
  which quick-add actions each sees, posts a notice through the space API and
  checks the More names. It also opens Programmes, starts Harvest
  thanksgiving (9 tasks in 4 stages) and checks both create requests.
- [`test/modules/individual/new_gig_test.dart`](../test/modules/individual/new_gig_test.dart)
  checks the Harvest template's stages and milestones and that New programme
  creates the project with its plan.
- [`test/modules/church/church_live_records_test.dart`](../test/modules/church/church_live_records_test.dart)
  covers `prayed_by` and `by_id`, first-timer contacts and notes, gifts named
  from `member_id` with the monthly total, and notice load, post, validation
  and removal.
- Not run on a device or simulator, or against the live backend.

**Not yet integrated**

- Performance is listed for everyone, as for Alumni; the web may limit it to
  admins.

## Specials · Event details, guest import and RSVP

Approved Event workspaces use the Event planner API. Home shows the event
from `GET /event/get-event/{workspace_id}/` in the web planner's overview
(see **Event Home** below), and its hero's edit button opens the details
form. The event screen's **Guest list** uses the designed list with guests
from `GET /event/list-guests/{workspace_id}/`. Its **Overview** tab goes back
to Home.

| Screen action | Request |
| --- | --- |
| Save details | `PUT /event/update-event/{workspace_id}/` with `name`, `hosts`, `tagline`, `date`, `start_time`, `venue`, `address`, `dress_code`, `capacity`, `budget`, `rsvp_deadline`, `description`, `meal_options` and `groups` (lists, from comma-separated text), `gift_note`, `faqs` (`[{q, a}]`, blank questions dropped) and `rsvp_open`; an emptied text field is sent as `null` |
| Guests can RSVP (share sheet) | `PUT /event/update-event/{workspace_id}/` `{name, rsvp_open}`, as the web's share dialog sends it |
| Add guest / Edit guest | `POST /event/save-guest/{workspace_id}/` with `id` (`null` to add), `name`, `email`, `phone`, `group`, `party_size` (1–100), `meal`, `dietary`, `table_id`, `note`, `vip`; blank fields and unpicked options go as `null`. Groups and meals come from the event's `groups` and `meal_options`, tables from its `tables`. Save and add another keeps the sheet open. An edit reloads first and stops if the guest has gone or been renamed |
| Import list | `POST /event/import-guests/{workspace_id}/` with `text` (the pasted lines, as the web sends them: one `name, phone-or-email, seats` per line) and `group` when "Put them all in" picks one |
| Record their reply | `POST /event/guest-action/{workspace_id}/` `{action: set_rsvp, guest_ids: [id], rsvp}` with `attending`, `maybe`, `declined` or `invited` |
| Mark invitation sent | `guest-action` `{action: invite, guest_ids: [id]}`, shown for guests not yet invited |
| Bulk (long-press a guest, or tick their box, then the selection bar) | One `guest-action` for every picked id: Send invites (`invite`); Mark as an RSVP (`set_rsvp`), Move to group (`set_group`, `group: null` for none), Seat at table (`set_table`, `table_id: null` for none) or Remove (`delete`, after a confirmation). It reloads first and stops if any picked guest has gone or been renamed |
| Remove a guest | `guest-action` `{action: delete, guest_ids: [id]}` |

Guest writes don't document a list response, so the app reloads the event
and guests after each one. Before a reply, invitation or removal it reloads
and confirms the guest still exists under the same name.

**Values.** RSVPs show as Attending (`attending`), Maybe, Can't come
(`declined`), Invited (`invited`) and Not invited yet (`not_sent`). The budget
is naira, as in the API's examples: the form accepts separators such as
`8,500,000.50` and sends a number (`8500000.5`). Capacity is whole guests,
0 to 100,000; a start time is 24-hour `HH:MM`. An import line needs a name,
at most three parts, and 1 to 100 seats when seats are given.

**Sharing.** Home's **Share invite** opens the web's share sheet: the guest
link `PUBLIC_WEB_URL/e/{share_token}` (as the web builds it) to copy, send
through `https://wa.me/?text=` or open, the RSVP switch and the personal-links
hint. **Guest page** opens the same link. Without a `PUBLIC_WEB_URL` https
origin or a `share_token` the sheet says the link isn't ready. The guest
list's own **Share RSVP link** stays hidden.

**Verification**

- [`test/modules/event/live_event_test.dart`](../test/modules/event/live_event_test.dart)
  maps RSVPs and party sizes, saves details (validation, separators, cleared
  fields, the web-only fields and the RSVP switch), imports guests, invites,
  records a reply, rejects an unknown reply, refuses a stale removal, and
  walks the guest list, Home and the share sheet.
- Not yet run against the live backend or on a device. The public guest page
  (`/public/event/{share_token}/`) has not been checked in a signed-out
  browser, which the earlier plan asked for before sharing from the app.

**Not yet integrated**

- Personal per-guest links (`?code=`).

Search (name, group, phone, email) and the group filter run on the loaded
list, as on the web. Door check-in keeps the search but drops the reply and
group filters.

## Specials · Event Home, quick add, checklist and notices

Event Home matches the prototype and the web planner's overview: the
header has search and profile-on-logo, the bottom bar (Home, My tasks, Chat,
Review, More) and a quick add. The event screen keeps the same header, bar
and quick add on every tab.

- **Hero**: a countdown from `date` (or "Set a date", "It's today!",
  "This event has passed"), hosts, name, date · start time · venue, tagline
  and dress code, with Share invite, Guest page and edit.
- **Tiles**: Seats confirmed (attending party sizes of `capacity`),
  Awaiting reply (`invited` + `not_sent`, "RSVP by" the deadline), Budget
  used (committed vendors of `budget`, cancelled excluded) and Next up (the
  `live` programme item, else the first `pending` one, else the first, by
  `start`).
- **Cards**: RSVP progress, meal choices (attending guests' `meal`, by
  party size), vendor payments due in two weeks and today's summaries from
  `GET /routine/list-summaries/{workspace_id}/` (as on Church, Alumni and
  Estate).
- **Quick add** (the prototype's six): Check in guests opens the guest list
  at the door (`mode=door`), Seat guests, Pay a vendor, Run the day (the
  Programme tab; the run itself is a server write, so it isn't started
  for you), Guest list and New task.
- **More** follows the web sidebar: EVENT (Guest list, Seating, Vendors,
  Programme, Checklist, Notices), WORK and PEOPLE, with the event's words for
  Plans, Crew check-in and Planning team.

The **Checklist** and **Notices** tabs use the Space API's `prep` and
`notices` modules; Home doesn't load the space.

| Screen action | Request |
| --- | --- |
| Load | `GET /home/get-space/{workspace_id}/` (fails as invalid if `prep` is missing) |
| Add to-do | `POST /home/space-action/{workspace_id}/` `{module: prep, action: add, fields: {title, owner?, due?, note?}}`; `owner` is the picked member's user id, as the web sends it |
| Move a to-do on | `{module: prep, action: status, item, status}` with `open`, `doing` or `done` |
| Remove a to-do / notice | `{module: prep or notices, action: remove, item}`, after a confirmation |
| Post a notice | `{module: notices, action: add, fields: {title}}` |
| Who (picker) | `GET /workspace/list-members/{workspace_id}/?status=active`, every page |

Status changes and removals reload first and stop if the row has gone or
been renamed.

**Verification**

- `live_event_test.dart` (`event_home_cases.dart`) checks the checklist and
  notice payloads, stale-row handling, Home's hero and tiles, the share
  sheet's RSVP switch, all six quick add actions, door mode from Check in
  guests, adding and moving a to-do, posting a notice and the More groups.
- Not yet run against the live backend or on a device.

## Specials · Event seating and door check-in

The Seating tab loads the Event API's tables and guest assignments. The floor
plan uses each table's position and shape. Guests keep their group when
their table assignment changes. Seating totals use the party size when an
attending or maybe guest has no positive confirmed headcount.

| Action | Dedicated Event request |
| --- | --- |
| Add, edit or remove a table | `PUT /event/update-event/{workspace_id}/` with the latest complete `tables` list and stable table IDs |
| Assign or unassign a guest party | `POST /event/guest-action/{workspace_id}/` with `action: set_table`, `guest_ids`, and `table_id` set to the chosen ID or `null` |
| Check in an attending party | `POST /event/guest-action/{workspace_id}/` with `action: check_in` and `guest_ids`. Reversing it sends `undo: true`. |

Before a write, the app reloads the Event snapshot and checks the table,
party size, and status as applicable. It checks available seats before
assignment and prevents removing a table with assigned guests. The screen
reloads after each operation. A new table keeps the same draft ID when
retried after a lost response. Live seating uses explicit assignments.

## Specials · Event vendors and payments

The Vendors tab, Home budget card, and **Pay vendor** in Quick add open
the board. The board reads the dedicated Event vendor list and displays
the event budget, quotes, balances and payment history.

| Action | Dedicated Event request |
| --- | --- |
| Load vendors and payments | `GET /event/list-vendors/{workspace_id}/` |
| Add or edit a vendor, including status | `POST /event/save-vendor/{workspace_id}/` with the editable vendor fields and the existing ID when editing |
| Record a payment | `POST /event/vendor-action/{workspace_id}/` with `action: pay`, `vendor_id`, `amount` and optional `note` |
| Remove a vendor | `POST /event/vendor-action/{workspace_id}/` with `action: delete` and `vendor_id` after confirmation |

Quotes and payments are sent as naira numbers. The app checks the latest
balance before recording a payment and refreshes the vendor list after a
write. A failed request refreshes the record before the user can retry.
Cancelled vendors are excluded from committed and outstanding totals.
Payments already recorded against them remain part of total paid.

The add and edit sheet follows the web's vendor dialog: business name, a
category tile grid (venue to other, with the web's icons), contact person,
phone, email, stage, quoted price, next payment due (date picker),
arrival time (time picker, sent as `HH:MM`), a five-star rating and what
they're providing. Like the web, a blank quote is sent as `0` and an
unrated vendor as `rating: 0`; tapping the chosen star again clears it.
The payment sheet ("Payment to {name}") shows paid against the quote and
earlier payments, and prefills the amount with what is left. Removing a
vendor asks first and warns that their payments go and programme items
lose the vendor.

The board lists every vendor as a full-width card with its stage, so
none is hidden off-screen on a phone (the web's sideways stage columns
are not used on mobile).

Vendor portal sharing remains pending signed-out verification.

## Specials · Event programme

The Programme tab and Quick add's **Run the day** open the dedicated
Event programme. The timeline keeps the order returned by the server
and shows each item's start time, duration, segment and status.

| Action | Dedicated Event request |
| --- | --- |
| Load the programme | `GET /event/list-programme/{workspace_id}/` |
| Add or edit an item | `POST /event/save-programme-item/{workspace_id}/` with title, segment, `start`, `duration_min`, optional location, owner, vendor and notes, and the guest visibility flag |
| Move or remove an item | `POST /event/programme-action/{workspace_id}/` with `action: move` or `delete`, the `item_id`, and `dir: up/down` for moves |
| Retime the programme | `programme-action` with `action: retime` and the new `start` |
| Start, advance or finish | `programme-action` with `action: set_status`, `item_id` and `status` |

The add and edit sheet follows the web's "Add to the programme" dialog:
what happens, the part of the day as four coloured tiles, a start time
picker (sent as `HH:MM`), minutes with 5/15/30/60 shortcuts, where, who
leads it, vendor, cues and notes, and "Show on the guests' page". Like
the web, a new item defaults to the last item's part of the day and
place, starts when that item ends (14:00 when the programme is empty),
runs 15 minutes and is shown to guests. Line up times uses a time picker
too.

Run mode follows the server's live item. Starting or advancing sets
the selected item live, and the API marks earlier items done. Finishing
marks the final live item done. The app checks the latest schedule before
each change and reloads after saving. Guest programme visibility is saved
with each item. Public sharing awaits signed-out verification.

## Workspace approval

**Code:** [`awaiting_approval_screen.dart`](../lib/modules/authentication/presentation/awaiting_approval_screen.dart), the sign-in notifier ([`sign_in_notifier.dart`](../lib/modules/authentication/application/sign_in_notifier.dart)), and Home's routing in [`live_home_screen.dart`](../lib/modules/home/presentation/live_home_screen.dart).

### Live mode

| Situation | Backend | App |
| --- | --- | --- |
| Signed in, nothing approved yet (after sign-up or adding a workspace) | `GET /workspace/list-workspaces/` returns `approval_status` and `rejected_reason` | Home shows the waiting page. The list re-checks every 30 seconds while anything is pending, and on pull-to-refresh. Once a workspace is approved, the sign-in loading page runs, then the dashboard opens. |
| Sign-in when only pending workspaces exist | `/auth/login/` answers `403` with `code: workspace_pending_approval` and no token | The sign-in screen shows the waiting page with the server's `detail`. It retries the login every 30 seconds with the credentials held in memory only, never stored. Success continues as a normal sign-in. |
| Wrong email or password | `/auth/login/` answers `401` with `detail: "Invalid email or password."` | The toast shows the server's `detail`. Every account error does: `accountErrorMessage` uses `detail` when there is one, then the failure code, then the status. A login `401` without a detail says "That email and password don’t match" (`AccountFailure.invalidCredentials`), never the session-expired message. In debug builds a refused sign-in or sign-up logs its endpoint, status and the server's reply under `AUTH`, never the request body. Sign-out deletes the access token, refresh token and integrity hash, so the next sign-in starts clean. |
| Sign-in when every workspace was declined | `403` with `code: workspace_rejected`, reason in `detail` | The declined version of the page shows `detail`. It doesn't retry. |
| Social sign-in refused for approval | The OAuth callback answers the same `403` | The waiting page shows `detail` without re-checking, because the callback code is single-use. |

`AccountFailure` now carries the response `detail` alongside `code`.

### Tests

- `test/modules/authentication/awaiting_approval_test.dart`: pending and declined layouts.
- `test/modules/authentication/sign_in_approval_test.dart`: a `403` approval at login opens the waiting page instead of a toast, and the held sign-in succeeds once approved.

### Not yet integrated

- The backend docs suggest polling every 15 to 30 seconds. The app uses 30 seconds in both places.
- A "contact support" action for declined workspaces has no endpoint or design yet.

## Settings

**Code:** [`lib/modules/settings/`](../lib/modules/settings/)

Settings is a hub. The account and alert rows open their own pages, ported from the web app's settings sections. Keyboard shortcuts stay on the web.

| Page | Files | Live requests |
| --- | --- | --- |
| Profile | `presentation/profile_settings_screen.dart`, `application/profile_settings_controller.dart` | `PATCH /auth/update-profile-json/` with first and last name, job title, department and phone. With a new photo: `PUT /auth/update-profile/` (multipart, through `ProfileSetupRepository`). Department and phone are always sent, so clearing them clears them on the server. |
| Password & email | `presentation/security_settings_screen.dart`, `application/security_settings_controller.dart` | `POST /auth/update-password/` (then every session ends and the app returns to Welcome); `POST /auth/request-email-change/`; the code from the email goes to `POST /auth/confirm-email-change/`. Requests go through `AccountActions`. |
| Birthday | `presentation/birthday_settings_screen.dart`, `application/birthday_settings_controller.dart` | `PUT /birthday/set-my-birthday/` with `date_of_birth` (or `null` to remove it) and `visibility`. The date is read from the session account (`date_of_birth`, `birthday_visibility`). |
| Notifications | `presentation/notification_settings_screen.dart`, `application/notification_preferences_controller.dart` | `GET /notification/get-preferences/{workspace_id}/`; each switch sends one event to `PUT /notification/update-preferences/{workspace_id}/`, always with its `in_app`, `email` and `whatsapp` values. A WhatsApp column appears once a number is linked (see [WhatsApp](#whatsapp)). The digest sends `digest_enabled` (with the `digest` event's email) or `digest_time`. |
| Sounds & alerts | `presentation/alert_settings_screen.dart`, `application/device_settings_controller.dart`, `core/services/alert_tone_service.dart` | None. As on the web, these stay on the device. `AlertToneService` synthesises the web app's tones as WAV audio and plays them with `audioplayers`. |
| Blocked people | `presentation/blocked_people_screen.dart` with `widgets/live_blocked_people.dart`, through Chat's `chatBlockedProvider` | `GET /chat/list-blocked/{workspace_id}/`; Unblock sends `DELETE /chat/unblock-user/{workspace_id}/{user_id}/`, and its Undo blocks again with `POST /chat/block-user/{workspace_id}/`. The settings row counts the same list. Blocking starts from a DM's details sheet (see [Chat](#chat)). |
| Delete account | `presentation/delete_account_screen.dart`, `application/delete_account_controller.dart`, `data/account_deletion_repository.dart` (live part) | `DELETE /auth/delete-account/` with `{"reason": "<code>"}` or `{"reason": "<code>: <details>"}`, where the code is the picked reason (`not_useful`, `too_complex`, `privacy`, `another_app`, `too_many_notifications` or `other`). The server soft-deletes the account at once and every token stops working, so on success the app shows "Your account has been deleted", clears the local session and opens Welcome. A `401` (already deleted or expired) ends the session and opens Sign in. Other failures keep the form and toast the connection message or a generic retry. |

- **Hub:** the old "Sounds & vibration" switch became the Sounds & alerts page, and an existing choice carries over as its master switch. Changing preferences refreshes the hub's Reviews & mentions and Daily report switches.
- **Tests:** `test/modules/settings/settings_test.dart` (live request bodies, rollback, profile and birthday) and `test/modules/settings/settings_pages_test.dart` (validation, birthday rules, device storage, tone rendering), `test/modules/settings/delete_account_test.dart` (reason, consent, the DELETE body, `401`, and signing out to Welcome), plus the settings pages widget test in `test/widget_test.dart`.

### Not yet integrated

- **Alert tones:** they play as previews in Settings. Playing them for incoming chat and notification events, and the web's spoken reminder voice, aren't wired up yet. A spoken voice would need a text-to-speech package.

## WhatsApp

**Code:** [`lib/modules/whatsapp/`](../lib/modules/whatsapp/). Ported from the web's `features/whatsapp/`. Contract: `design/backend/docs/whatsapp_docs.md` and `whatsapp_integration.md`.

| Layer | File | Role |
|---|---|---|
| Models | `domain/whatsapp_link.dart` | `WhatsAppLink`, the held number (`WhatsAppHold`), `WhatsAppFailure` with a `WhatsAppLinkError` per refused status, and the phone, bot-chat and command helpers. |
| Repository | `data/whatsapp_repository.dart` with `live_whatsapp_repository.dart` | `WhatsAppRepository` and `whatsAppRepositoryProvider`. One number per account, so there's no workspace in the paths. |
| Controllers | `application/whatsapp_controller.dart` | `whatsAppLinkProvider` loads the link and verifies, toggles alerts and unlinks. `whatsAppFlowProvider` runs the three steps and checks the number (E.164) and the 6-digit code. |
| Screen | `presentation/whatsapp_settings_screen.dart` with `widgets/` | Settings › WhatsApp: the pitch and example chat, the steps, the linked card, and the command list. |

The bot's number is `AppConstants.whatsappBotNumber` in [`lib/core/constants/constants.dart`](../lib/core/constants/constants.dart). It builds the `wa.me` link behind Open WhatsApp and the QR code. An empty value hides both.

### Live mode

| Screen action | Endpoint |
|---|---|
| Page and Settings row | `GET /whatsapp/get-link/` (`null` means not linked) |
| Step 1, Continue | `POST /whatsapp/request-link/` `{ "phone" }`. This sends nothing; the person still sends LINK. |
| Step 3, Link number | `POST /whatsapp/verify-link/` `{ "code" }` |
| WhatsApp alerts switch | `PUT /whatsapp/update-preferences/` `{ "notifications_enabled" }` |
| Unlink | `DELETE /whatsapp/unlink/` |
| Per-event WhatsApp column | The `whatsapp` flag on the notification preferences (see [Settings](#settings)) |

- **Flow:** the number is optional; "I've already sent LINK" skips it. Open WhatsApp opens the chat with LINK typed in, and the page then moves to the code step. The QR code opens the same chat on another phone, and the number can be copied.
- **Errors:** 400, 404, 422 and 429 show under the field; 409 shows as "already linked". A 409 on request-link first reloads the link, in case this account was linked on another device. Other failures are `AccountFailure` toasts.
- **Routing:** `whatsappSettings` (`/settings/whatsapp`) is on the live router allowlist.

### Tests

[`test/modules/whatsapp/whatsapp_test.dart`](../test/modules/whatsapp/whatsapp_test.dart) covers:

- **Helpers:** phone normalising, the profile-phone suggestion and the bot link.
- **Live:** every endpoint's body, `null` from get-link, and each refused status as a typed failure.
- **Steps:** number and code checks, linking, and a 409 that turns out to be an existing link.
- **Screen:** linking from start to finish, and the WhatsApp column appearing in Notifications.

### Not yet integrated

- **Server-sent codes:** the web has a "send me a code" option waiting on Meta's message template. Like the web, the app only offers messaging LINK to the bot.

## Individual · Gig pages and new tasks

**Code:** [`lib/modules/projects/presentation/project_detail_screen.dart`](../lib/modules/projects/presentation/project_detail_screen.dart) for gig pages, and [`lib/modules/tasks/presentation/individual_task_form.dart`](../lib/modules/tasks/presentation/individual_task_form.dart) for new tasks. Ported from the web's `features/projects/components/pm/tabsSimple.tsx`, `features/tasks/components/CreateTaskDialog.tsx` and `InviteAndClient.tsx`.

A gig is a project, so a gig card's **Open gig**, and Home's **Gig to watch**, open the project page on its Simple tabs: Overview, Work, Dates and Files. The page's **Add task** goes to Work's quick add, so the task belongs to the gig.

### Live mode

| Screen action | Endpoint |
|---|---|
| Open gig | `GET /project/get-plan/{project_id}/` (through `ProjectDetailRepository`) |
| Work › Add a task | `PUT /project/update-plan/{project_id}/` with a new task row (`deliverable`, `owner`, one day from today, `todo`). New work on an accepted deliverable reopens it as `changed` with the next version, as on the web. A gig with no deliverables (a quick gig) gets one named after the gig in the same save. |
| Add milestone | `PUT /project/update-plan/{project_id}/` with a new milestone row (`name`, `date`) |
| Home › Gig to watch | The `list-projects` rows Home already loads: `health`, `next_milestone` (`name`, `due_date`) and `stats` (`progress`, `overdue_tasks`). `gigToWatch` picks an at-risk gig first, then the most overdue tasks, then the soonest next milestone. |
| Home › Coming up | The `list-tasks` rows Home already loads, now with `reference`, `priority`, `project.name` and `status` on each row |
| New task › Image | `POST /file/upload/{workspace_id}/`, then the description gets `![name](url)` and the create request carries `file_ids` |
| New task › Create | `POST /task/create-task/{workspace_id}/` (or `create-task-with-files`) with `type: standalone`, the owner as assignee, `start_date` and `due_date` |

- **Who can add work:** managers can add to any deliverable; anyone else only to the deliverables they own (`PlanTaskEdits.addableFor`).
- **Routing:** `project` was already on the live router allowlist.

### Tests

- [`test/modules/projects/project_work_test.dart`](../test/modules/projects/project_work_test.dart) covers the add rules, adding a task for someone under a chosen deliverable, and the Dates calendar.
- [`test/modules/tasks/new_task_by_workspace_test.dart`](../test/modules/tasks/new_task_by_workspace_test.dart) covers the Individual form's draft and the description pictures.

### Not yet integrated

- **Plan rows to tasks:** the contract doesn't say whether the server creates a real task for a new plan row (filling `task_id`). Like the web, the app saves the row and opens the task once it has one.
- **Board and checklist views:** the web's Work tab also has these. The app shows the list grouped by deliverable.
- **Gig to watch promise dates:** the web's "now looks like X, promised Y" line needs the plan's forecast. Home shows the next milestone and its due date instead, without loading every plan.
