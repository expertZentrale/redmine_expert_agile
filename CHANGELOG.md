# Changelog – redmine_expert_agile

> 🇬🇧 English version · [Deutsche Version](CHANGELOG.de.md)

All notable changes to this plugin are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

This file is authoritative: the release workflow generates the GitHub release
notes from the section matching the pushed tag.

## [Unreleased]

## [0.15.1] - 2026-12-21

### Fixed

- **The board follows dark themes.** Under a dark theme on Redmine 7 the board, the backlog
  planner and the epic pages stayed white, and the column names and epic badges, drawn in the
  theme's light text on light headers, could not be read. Their surfaces, text and borders now use
  core's Open Color variables (`--oc-white`, `--oc-gray-*`), which dark themes redefine, and
  coloured cards, swimlanes, drop targets and WIP warnings mix their tint into the theme's surface.
  On a light theme the board looks as before, its greys now core's own; Redmine 5.x and 6.x, which
  have no such variables, keep the old colours. A theme that restyles Redmine by selector alone
  still gets a light board, now with readable text.
  ([#103](https://github.com/expertZentrale/redmine_expert_agile/issues/103))

## [0.15.0] - 2026-12-13

### Added

- **Sprint boards from the sidebar.** Open sprint boards directly from the project sidebar without
  losing the current board settings. The viewed sprint is highlighted separately from the active
  sprint, and editing has its own pencil link. The sidebar's sprint list is now shown to everyone
  who may view the board, not only to sprint managers, and includes sprints shared with the project.
  Contributed by [@ntenev](https://github.com/ntenev).
  ([#92](https://github.com/expertZentrale/redmine_expert_agile/issues/92),
  [#94](https://github.com/expertZentrale/redmine_expert_agile/pull/94))
- **The sprint on the issue page.** Wherever sprints are on and the project uses the board or the
  planner, an issue's page shows the sprint it is planned into, read-only and with the sprint's
  status, e.g. *Sprint 24 (Active)*. A sprint the reader may not see is shown as *(sprint not
  available)*, as in the issue list. Before, the sprint was only visible on the edit form.
  ([#93](https://github.com/expertZentrale/redmine_expert_agile/issues/93),
  [#98](https://github.com/expertZentrale/redmine_expert_agile/pull/98))
- **Sprint descriptions in the planner.** The planner's options panel has *Show sprint
  descriptions*, which puts each sprint's description under its lane header, as plain text with its
  line breaks. Off by default; kept in the session and in a saved planner like the other options.
  ([#95](https://github.com/expertZentrale/redmine_expert_agile/issues/95),
  [#98](https://github.com/expertZentrale/redmine_expert_agile/pull/98))
- **The sprint in bulk edit.** Redmine's bulk edit form has a *Sprint* field next to *Story
  points*, so several issues can be planned into a sprint, moved to another one or taken out of
  theirs (*none*) in one go. It lists the sprints every selected issue's project can plan into, or
  the target project's when the issues are moved too, and appears under the same conditions as the
  sprint field on the issue form: sprints on, and in each of those projects the board module and
  the *Manage backlog* permission. The change is journaled like one made on the issue form.
  ([#100](https://github.com/expertZentrale/redmine_expert_agile/issues/100))

### Fixed

- **Bulk edit forgot the chosen story points.** Picking another target project redraws Redmine's
  bulk edit form, and the story points field went back to *(no change)*. It now keeps the value,
  as core's own fields do.
- **A sprint change showed a missing translation.** The issue history and the notification email
  named the field *Translation missing: en.field_expert_agile_sprint* instead of *Sprint*. The
  label is now there in all eight languages.
  Contributed by [@ntenev](https://github.com/ntenev).
  ([#96](https://github.com/expertZentrale/redmine_expert_agile/issues/96),
  [#97](https://github.com/expertZentrale/redmine_expert_agile/pull/97))

## [0.14.0] - 2026-11-30

### Added

- **Polish translation** (`config/locales/pl.yml`), using the terms of Redmine core's Polish locale.
  Contributed by [@DefenduShootingSociety](https://github.com/DefenduShootingSociety).
  ([#89](https://github.com/expertZentrale/redmine_expert_agile/pull/89))
- **Epic picker on the issue form.** In projects with the Agile board or the backlog planner and
  an epic tracker, the issue form shows an *Epic* picker right under *Parent task*: the open epics
  of the project and its subprojects with their colour and progress, searchable by title or
  number, and *No epic*. Picking one fills in *Parent task*, so saving, permissions (*Manage
  subtasks*) and the history stay Redmine's. A subtask of a story shows its epic without a choice,
  since it belongs to the epic through the story; an epic gets no picker. No migration, no setting.
- **Add an issue under an epic from its page.** Beside an epic's progress, *Add Story* (named after
  the tracker) opens the issue form with the epic as parent task and the project's first tracker
  that is no epic tracker and that you may add issues with; Redmine's own *Add* under *Subtasks*
  starts with the epic's tracker. It comes back to the epic. Shown to users who may add issues and
  manage subtasks.

### Changed

- **An epic's progress on its page** now also shows in projects that plan with the backlog planner
  only, like the epic picker; it used to need the Agile board module.

## [0.13.0] - 2026-11-25

### Added

- **Epic tree on the issue list.** Sorted by *Parent task*, Redmine's issue list highlights
  epics: each epic row is tinted in the epic's colour (the same as its badge on the board), shows
  how many of its issues are done and folds its rows away; *Collapse all epics* folds them all at
  once, and the browser remembers what is folded. Tree lines replace the indent arrows, and every
  issue below an epic carries a bar in its colour, also when a filter leaves the epic itself off
  the list. A list in any other order, or grouped, is left as it was. No migration, no setting.
- **Epics and stories in the issue sidebar.** Projects with the Agile board or the backlog
  planner and an epic tracker get an *Epic views* section in the issue sidebar. *Epics and stories*
  opens the issue list with every status, sorted by parent task, with the Tracker, Status, Subject,
  Assignee, Sprint and % done columns. It is a link, not a saved query: nothing to set up, and
  projects that plan without epics do not see it.
- **Epic panel in the backlog planner.** While epics are on, the *Sprints* and *Versions* tabs
  show the project's open epics beside the lanes, with their colour and progress. Clicking one sets
  the *Epic* filter (*Without epic* and *All issues* as well), so lanes and totals follow; dropping a
  card onto an epic hangs the issue under it, onto *Without epic* takes it out of its epic, with the
  checks of the *Epics* tab. The card stays in its sprint or version.
- **List layout for the backlog planner.** Next to the columns, *List* stacks the lanes at full
  width — sprints first, backlog last — with one row per issue, and folds each lane down to its
  header. The switch sits beside *Sprints / Versions / Epics*, sticks for the session and is saved
  with a planner; the new setting *Default planner layout* picks the layout a planner starts in
  (columns by default).
- **Redmine's issue context menu on planner cards**, as on the board: right click or the ⋯ button;
  the planner redraws in place after a change.

### Changed

- **Epics are no longer cards in the backlog planner by default.** On the *Sprints* and *Versions*
  tabs the epic panel lists them, so — as on the board — the epics themselves stay off the lanes.
  *Hide epics as cards* in the planner options brings them back, for instance to drag an epic into a
  version; a saved planner keeps the choice.
- **The Epic card field is a default card field.** The *Default card fields* setting now defaults to
  `tracker,epic,assigned_to`; the badge only shows while epics are on. An installation that saved
  its own default card fields keeps them — add `epic` there to get the badge on boards and planners
  without a field selection of their own.

## [0.12.0] - 2026-11-20

### Added

- **Column order per saved Agile board.** Under **Columns and WIP limits** in the board options,
  the up/down buttons move status columns, and **Reset column order** restores Redmine's order.
  The order applies to that board only, and WIP limits stay with their statuses. Statuses sharing
  a prefix share one header only while they stand next to each other. Contributed by
  [@ntenev](https://github.com/ntenev).
  ([#76](https://github.com/expertZentrale/redmine_expert_agile/issues/76),
  [#80](https://github.com/expertZentrale/redmine_expert_agile/pull/80))
- **Epic filter.** The board, the backlog planner, the charts and Redmine's issue list can be
  narrowed to the issues of one or more epics — everything below them, including the stories of a
  nested epic, as the epic's progress bar counts them — or to issues with any epic or none. The
  filter offers the open epics of the project and its subprojects (on a cross-project issue list,
  every open epic you may see) and is there while epic trackers are chosen in the settings. Only
  epics you may see count, so the filter never reveals which issues sit under one you may not.
  On the planner's *Epics* tab, filtering to some epics also leaves only their lanes, and those of
  epics nested in them; *any* and *none* keep every lane to plan into.

## [0.11.0] - 2026-11-16

### Added

- **Board cards have Redmine's issue context menu.** Right-clicking a card (its number and subject
  included), or clicking the actions button (⋯) on it, opens the context menu the issue list has,
  with the entries your roles and the workflow allow on that issue: status, tracker, priority,
  target version, assignee, category, % done, custom fields, edit, copy, log time and delete.
  Ctrl-click and Shift-click select several cards for one change. A field changed from the menu is
  saved exactly as from the issue list, and the board then redraws in place, keeping its scroll
  position, rather than reloading the page: the card moves to its new column or lane, or leaves
  the board if it no longer matches the filters. A refused change is reported with Redmine's
  reason. Edit, copy, log time and delete work as in the issue list and come back to the board.
  ([#77](https://github.com/expertZentrale/redmine_expert_agile/issues/77))

### Fixed

- **The README no longer lists a backlog column on the board.** The board has none; issues are
  planned into sprints in the backlog planner, a page of its own.

### Changed

- **The tests also run on MySQL and PostgreSQL.** CI runs the suite on MariaDB for every supported
  Redmine version and, for the oldest and the newest (5.1 and 7.0), on MySQL 8.4 and PostgreSQL 17
  as well.

## [0.10.2] - 2026-11-04

### Fixed

- **Grouping the issue list by sprint works on MySQL.** The group counts read the sprint through
  a subquery that MySQL refuses under its default `ONLY_FULL_GROUP_BY` mode (MariaDB and
  PostgreSQL accept it), so a list grouped by *Sprint* failed with an error. The count now joins
  the issue's agile data row instead. Nothing changes on MariaDB and PostgreSQL.

## [0.10.1] - 2026-11-04

### Added

- **The README lists the bundled third-party components.** A new *Third-party components* section
  names Chart.js, the @kurkle/color library inside it and Coloris with version, copyright line and
  path, and carries the MIT License text.

### Changed

- **Wording.** The README and the plugin description call the plugin an independent
  implementation, and code comments explain the design without comparing it to other plugins.

## [0.10.0] - 2026-11-02

### Added

- **Spanish, French, Italian and Portuguese.** The UI ships in seven languages: `es`, `fr`, `it`,
  `pt` (Portugal) and `pt-BR` (Brazil) next to English and German. Redmine shows each user the
  language of their account (or the default language, when it is forced for logged-in users) and
  falls back to English for any other.
- **The locale files are tested.** `test/unit/locale_files_test.rb` fails when a language lacks a
  key of `en.yml`, has one that `en.yml` does not, orders them differently, or loses a `%{…}`
  placeholder.

## [0.9.1] - 2026-10-14

### Fixed

- **The global board was unreachable.** `/expert_agile/board`, the board across every project the
  user may see, answered 404 for everyone. `find_project_by_project_id` ran on the board action
  unconditionally, and with no project in the URL it resolves `Project.find(nil)` and renders 404
  — so the route that `authorize_global` guards on the very next line, that the README describes,
  and that the queries controller redirects to after a global board is saved, could never be
  opened. The filter now runs only where the URL names a project.
  Contributed by [@idevchris](https://github.com/idevchris).
  ([#56](https://github.com/expertZentrale/redmine_expert_agile/pull/56))

### Added

- **A menu entry for the global board.** It sits in the application menu, next to Projects,
  Activity and Issues, for anyone holding *View agile board* in at least one project. Before,
  nothing in the interface linked to the global board: it could only be reached by typing the
  URL, which is why the 404 above went unnoticed.
  Contributed by [@idevchris](https://github.com/idevchris).
  ([#56](https://github.com/expertZentrale/redmine_expert_agile/pull/56))

## [0.9.0] - 2026-10-13

### Added

- **Sprint filter and column on the issue list.** The core issue list gains a *Sprint* filter —
  one or more sprints, *Active sprint (automatic)* resolved each time the list runs, any sprint or
  none (the backlog) — and a *Sprint* column that sorts by the sprint's start date, groups the list
  by sprint and goes into the CSV export. Saved lists such as "everything in the current sprint",
  sprint exports and bulk edits of a sprint's issues become possible. Offered only in projects with
  one of the plugin's modules switched on, and on cross-project lists.
- **Complete a sprint in one step**, as in Jira. *Complete sprint* — in the project's sprint list and
  in the sprint's lane header in the backlog planner — shows what is done and what is still open, and
  moves the open issues to the next sprint, back to the backlog, or into a new sprint created on the
  spot (name counted up, dates following on). It closes the sprint and, if asked, makes the target
  the active sprint, so a board following the active sprint shows it right away. Every issue moves
  like a planner move — journaled, under the *Manage backlog* and *Edit issues* permissions and the
  issue's own validation; if a single issue cannot move, nothing is written and the page lists each refusal.
  Also as `POST …/expert_agile_sprints/:id/complete.json`.

### Fixed

- **A reopened issue left open work in a closed sprint.** A completed sprint keeps the issues done in
  it; reopening one of them later kept it in that sprint. Reopening now takes the issue out of a
  closed sprint and back to the backlog, recorded in its history.

## [0.8.0] - 2026-10-13

### Added

- **Epics, as in Jira.** Choose the trackers whose issues are epics under *Administration → expert
  Agile → Epics*; an issue belongs to the nearest epic above it in Redmine's subtask tree, so a
  story is a subtask of its epic and the story's subtasks belong to the same epic through it. No
  new table and no custom field: Redmine's parent filter, the REST API, the Gantt chart and the
  story point roll-up all see the same data. With the new **Epic** card field switched on, every
  card on the board and in the backlog carries its epic as a coloured badge linking to it, one
  colour per epic; the card tooltip names the epic too. Only epics the viewer may see are shown.
- **Epics are left off the board** by default, as in Jira — an epic is a container of work, not a
  card that moves through the columns. Switching off *Hide epics on the board* in the board options
  brings them back; column counts and totals follow what the board shows.
- **Swimlanes by epic.** *Epic* is offered as a swimlane field while epics are switched on: one
  lane per epic, titled and linked like the epic badge and in the same colour, plus a lane for
  issues outside any epic. Dropping a story into another epic's lane makes it a subtask of that
  epic, dropping it into the lane without an epic takes it out — through the issue form's rules
  (the right to manage subtasks, the issue's own validation) and into the issue history. A story's
  subtask belongs to its epic through the story and is refused by name rather than torn out of
  it; an epic is not dropped into another epic.
- **Planning into epics.** The backlog planner gains *Epics* next to *Sprints* and *Versions*: one
  lane per open epic, and the backlog lane holds the stories outside any epic. Dragging a story
  into an epic's lane makes it that epic's subtask, dragging it back takes it out, under the same
  rules as on the board. A story's subtasks follow their story and are not cards of their own.
- **Epic progress.** Every epic lane — on the board and in the planner — and the epic's own issue
  page show how far the epic is along: a bar with the share done, by story points where the work
  is estimated and by issue count where it is not, with the numbers behind it in its title. A move
  refreshes the bars of both epics it touched.
- **The tree on the card.** With the *Epic* card field on, a story's subtask names its story under
  the epic badge (Epic, then ↳ story), and the card tooltip shows the whole path. A new
  **Subtasks** card field shows a story's subtasks as "Subtasks done: 2/5" with a thin bar, folding
  open into the list with each subtask's status — plain `<details>`, no script.
- **Epic overview.** A new *Epics* tab next to the board lists every open epic of the project as a
  folding block: its progress, and below it the stories with their subtasks indented, each with
  status, assignee, story points and its own subtask progress. Closed epics are a click away. Only
  issues the viewer may see are listed; the tab exists while epics are switched on.

### Fixed

- **The planner refreshes the lane a card leaves.** Moving a card from one sprint, version or epic
  to another used to leave the source lane's count and story points as they were until a reload;
  the move now answers for that lane too.

## [0.7.1] - 2026-10-05

### Added

- **The board's column headers stay in view.** Scrolling down a board taller than the window, the
  status headers stop at the top edge of the window and stay there until the board's last row has
  passed, so a long column never loses its name. They follow the board's sideways scrolling.
  Contributed by [@idevchris](https://github.com/idevchris).
  ([#53](https://github.com/expertZentrale/redmine_expert_agile/pull/53))

## [0.7.0] - 2026-10-02

### Added

- **Dropping a card into another swimlane sets the field the lanes are grouped by** (#37), for
  assignee, priority, category and target version: hand a card over, raise it, triage it, plan it.
  The drop is the issue form's edit with the issue form's rules (the right to edit the issue,
  fields the workflow makes read-only, the issue's own validation), lands in the issue history,
  and is saved together with a column change or refused together with it. Dropping into the
  unassigned lane is not undone by "Assign to me when moving a card". Lanes by project, tracker, status or author
  cannot be dropped into.
  Contributed by [@idevchris](https://github.com/idevchris).
  ([#37](https://github.com/expertZentrale/redmine_expert_agile/issues/37),
  [#51](https://github.com/expertZentrale/redmine_expert_agile/pull/51))

### Fixed

- **A card dropped into another swimlane was drawn there, but its lane was never written** (#37).
  The status change that came with the drop was saved, the lane was ignored, and the card showed a
  lane membership the database did not hold until the next reload. A card now stays in its own
  lane: other lanes are marked blocked while it is dragged, and the card snaps back from them
  without a request or a message. The server refuses such a move as well, status change included,
  should one reach it. Lanes of the four fields above take the card and write it.
  Contributed by [@idevchris](https://github.com/idevchris).
  ([#37](https://github.com/expertZentrale/redmine_expert_agile/issues/37),
  [#51](https://github.com/expertZentrale/redmine_expert_agile/pull/51))
- **Swimlane totals went stale after a move.** The lane bands kept their issue and story point
  counts until the next reload. A move now answers with the totals of every lane, and a card whose
  lane changed as a side effect of the move (claiming it on a board grouped by assignee) is put
  into its new lane.
  Contributed by [@idevchris](https://github.com/idevchris).
  ([#37](https://github.com/expertZentrale/redmine_expert_agile/issues/37),
  [#51](https://github.com/expertZentrale/redmine_expert_agile/pull/51))

## [0.6.1] - 2026-10-01

### Fixed

- **Creating an issue with story points or a sprint failed.** The new-issue form sends the agile
  fields as soon as story points or the sprint selector are shown, even left empty, and the save
  then failed with "Issue cannot be blank" — the same for `POST /issues.json` with
  `expert_agile_data_attributes`. The agile row is now validated against its issue rather than the
  not-yet-assigned `issue_id`. ([#48](https://github.com/expertZentrale/redmine_expert_agile/issues/48))

## [0.6.0] - 2026-09-28

### Added

- **The board shows where a card may go before it is dropped.** Picking a card up marks every
  column allowed (green) or blocked (striped) for that card, from the same workflow check the
  server enforces moves with: tracker, status, the user's roles, author- and assignee-only
  transitions, open subtasks and blocking issues. A blocked column does not accept the drop.
- **Workflow demo data for testing the board by hand.** `scripts/seed_board_workflow_demo.rb` and
  its teardown build projects with restrictive, role-dependent workflows and one saved board per
  swimlane field, on the disposable screenshots stack. Development only; not part of the plugin's
  runtime.

### Fixed

- **A cancelled drag left the card in the wrong column.** Pressing Escape or letting go outside
  the board left the card wherever the pointer last was, with no request sent, until the next
  reload. The card now goes back to where it was picked up.
- **A status change another plugin undid was reported as saved.** A move whose save passed but
  whose status did not reach the database answered with success, and the card jumped back on the
  next reload. The move is now refused with a message naming both statuses.
- **Swimlanes are offered for record fields only.** Grouping a board by % done, a date (start,
  due, created, updated, closed) or the private flag answered with HTTP 500. None of those is a
  lane a team works in or a value a card should be dragged into, so they are no longer offered;
  swimlanes are project, tracker, status, priority, author, assignee, category and target version.
  A board saved with swimlanes by one of the withdrawn fields opens ungrouped (#37).
- **Swimlanes silently disappeared when no issue on the board had a value for the chosen field,**
  so the board looked ungrouped. It now shows the single "(none)" lane.

## [0.5.5] - 2026-09-27

### Security
- **Planning an issue into a sprint needs the planning permission everywhere.** The backlog
  planner requires *Manage backlog*, but the issue form, bulk edit, the issue REST API and the agile
  data endpoint accepted a sprint from anyone who may edit the issue. They now require the same
  permission, and the issue form no longer offers the sprint field without it. The nested agile
  attributes accept only story points and the sprint, so the board rank can no longer be written
  through them.
- **An open issue could be planned into a closed sprint**, rewriting that sprint's burndown and
  velocity after the fact. Only open or active sprints are accepted now.
- **Deleting a shared sprint silently removed issues of other projects from it.** A sprint that
  issues of other projects are planned into can no longer be deleted, as Redmine refuses to delete
  a version that is still in use.
- **Velocity and cycle time loaded every visible issue.** They are now held to the chart item limit
  like the other charts. (#41)

## [0.5.4] - 2026-09-27

### Security
- **The REST agile data endpoint let a user who may only add notes change story points and
  sprints.** `PUT /issues/:id/expert_agile_data` was exempt from the permission check and gated
  only on `Issue#editable?`, which is true for anyone who may add notes, and it worked even with
  the agile module disabled. It now needs *Edit agile board* in the issue's project and the same
  right to change these fields as the issue form, and it saves through the issue, so a sprint
  change appears in the history. `GET` now needs *View agile board*.
- **A saved chart of another user opened by its id.** The charts page looked up `query_id` without
  checking visibility, so private and role-restricted charts opened with their name, filters and
  date range. It now resolves them like boards and backlogs do.
- **Anyone with the permission to manage public views in one project could publish a global board,
  chart or backlog.** A global view is listed in every project; publishing one is now reserved to
  administrators, as in core, and editing a view is held to the same rule as creating one.
- **One chart request could compute millions of daily buckets.** The date range had no bound; it is
  now capped at three years.
- **An issue moved to another project kept a sprint the new project cannot use.** It stayed
  invisible to that sprint's backlog and kept the sprint from being closed. The sprint is now
  dropped on the move, as core does for the target version, and the history records it.
- **Sprints of archived projects were still offered and accepted**, as core's shared versions are
  not.
- Smaller hardening: move neighbours and the rank fallback consider visible issues only, `%` and `_`
  in the backlog search are literal, story points beyond the column's range are a validation error
  instead of a server error, and a sprint name in a notification mail's text part is no longer
  looked up a second time. (#39)

## [0.5.3] - 2026-09-27

### Security
- **Any sprint of any project could be written onto an issue, and its name then read from the
  issue history.** The issue form, bulk edit and the issue REST API set the sprint through nested
  `expert_agile_data_attributes`, which accepted any sprint id. A user allowed to edit issues in
  one project could put a sprint of an unrelated, invisible project on their own issue and read
  that sprint's name in the history, so walking the ids revealed every sprint name in the
  instance. The same request also parked issues in other projects' sprints, which then could no
  longer be closed. A sprint is now accepted only if it belongs to the issue's project or is
  shared with it, the set the backlog planner and the agile data endpoint already used. The
  history names a sprint only when the reader could see it anyway, and shows the bare id
  otherwise, which also covers journals written before this fix. (#32, thanks @idevchris)

- **The backlog planner let a user re-plan issues they were not allowed to change.** The planning
  permission was checked on the project in the URL only, while the moved issue could be any
  visible one. Planning rights in one project were enough to take issues of any other project out
  of their sprint or target version. The move also wrote the field directly and accepted anyone
  who may add notes, bypassing both the edit permission and read-only fields from the workflow.
  A move now needs the planning permission in the issue's own project and the same right to
  change the sprint or target version that the issue form requires, read-only fields included. (#33, thanks @idevchris)

- **Moving a card changed the status of issues the user was not allowed to edit.** The board
  accepted any user who may add notes, and checked the target status against the workflow only.
  The workflow also counts roles that may merely add issues, so a role with `add_issues` and
  `add_issue_notes` but no edit permission could close any visible issue by dragging it, which the
  issue form refuses. A status change on the board now also needs the right to change the status
  that the issue form requires. With "Assign to me when moving a card" switched on, the claim now respects
  that right and a read-only assignee from the workflow as well, and it no longer claims a card
  that was only reordered within its column. Reordering cards within a column is otherwise
  unchanged. (#34, thanks @idevchris)

- **Any sprint manager could share a sprint with every project in the instance.** The sprint's
  sharing was accepted as sent, so one project member picking "With all projects" put the sprint's
  name and dates into the issue form, the board's sprint picker and the backlog planner of every
  project, in front of external users of other customers too, and let every project plan into it.
  Sharing now follows the rules Redmine applies to versions: with all projects only for
  administrators, with the project tree or hierarchy only for users who manage sprints in the root
  project. The form offers only what the user may choose, and the REST API refuses the rest. A
  sprint an administrator has shared stays editable for the project's sprint managers. Sprints
  that are already shared wider than this stay as they are; an administrator should review them. (#35, thanks @idevchris)

- **Story point totals counted issues the reader could not see.** The total on a parent issue's
  page summed every subtask, including private ones and ones in projects the reader has no access
  to, so the difference to the parent's own points showed how much work was hidden there. The
  sprint REST API likewise reported `issue_count` and `story_points` over every issue in a shared
  sprint, whichever project it belonged to. Both now count only issues the reader may see, as
  Redmine does for the estimated time total. (#36, thanks @idevchris)

## [0.5.2] - 2026-09-24

### Fixed
- **On a parent project's board, moving a subproject card showed that subproject's counts.** With
  swimlanes by project, a move inside a subproject's lane turned the column headers into that
  lane's counts, and a move in another lane turned them back to the total. The server rebuilt the
  board for the moved card's own project instead of the board it was dragged on, and because that
  looked like a different board, the move also replaced the board kept in the session with a
  default one. The board now tells the server which board the card sits on, the counts are taken
  over that board, and a move never writes the session board. Only a board the user may open is
  accepted: a project that contains the card and grants the board permission, or the global board
  with the board permission granted globally. (#30) Permissions are still checked on the card's own project.

## [0.5.1] - 2026-09-24

### Fixed
- **Column counts after a move were the counts from before it.** `board_scope` asks
  `board_columns` for the status ids it filters on, and `update` builds the siblings scope
  through `board_scope` before it saves the issue, so `@board_columns` was already memoised
  with the pre-move aggregates by the time `move_payload` read it back. Every cross-column
  drag reported the board as it stood one move ago: counts, estimated-hours and story-point
  totals, and `over_wip_limit`, so a column could be drawn inside its WIP limit while it was
  already over it. The aggregates are now dropped after the issue is saved. (#28, thanks
  @idevchris)
- **Cached charts ignored the viewer's language and the status names.** The chart cache key covered
  the issues and the query, but not what a chart is rendered with. Within the cache window
  (`chart_cache_minutes`, 60 by default) a German viewer got the English chart an English viewer had
  just loaded — titles, axes and series names — and a renamed or reordered status kept its old band
  in the cumulative flow until the entry expired. The key now also covers the locale, the viewer's
  today (measured lines stop there), the *Exclude weekends from the ideal line* and *Show future
  data on charts* settings, and a fingerprint of the issue statuses. Because the entry is shared
  between viewers, it also covers exactly which issues the viewer may see and the viewer's time
  zone: two users with the same issue count but different permissions no longer get each other's
  chart, and journals are bucketed into the right days for each zone. (#27)

## [0.5.0] - 2026-09-23

### Changed
- **Card colours can be any colour.** The colour screen uses a [Coloris](https://coloris.js.org/)
  picker (vendored, MIT) instead of a grid of 18 radio swatches: a colour area, a hue slider and
  a hex field, with the same 18 palette shades as swatches. Colours are stored as `#rrggbb`;
  migration `005` converts every stored palette name to the hex it stood for, so existing boards
  look the same. A card's background tint is now computed from its colour and kept light
  whatever was picked, and cards, column headers, swimlanes and backlog lanes each take their
  colour from one CSS rule instead of one per palette entry. A value that is not a colour is
  refused by name and leaves the old colour in place, and the rest of the form is still saved.
  Scripts that set a colour directly (`tracker.color = ...`) now pass hex (`#3d7ec4`); palette
  names are rejected.

## [0.4.0] - 2026-09-23

### Added
- **Sprint boards.** The board can be narrowed to one sprint from a new *Sprint* selector in its
  options panel, or with `sprint_id=<id>` in the URL; *Active sprint* (`sprint_id=active`) follows
  whichever sprint is running, so a saved sprint board survives the next iteration unchanged.
  Columns, counts and story-point totals cover only that sprint's issues. The `sprint_id` option
  was already accepted and saved, but never narrowed the board (#21).
  Only sprints the project may plan into resolve — closed ones included, so a finished sprint
  can be reviewed; any other id, or *Active sprint* while none is running, shows an empty board
  rather than passing every issue off as the sprint.

### Fixed
- **`release.yml` accepted malformed tags.** The semver check allowed the optional suffix to begin
  with `.`, so `v1.2.3.4` validated as semver, and accepted empty identifiers such as `1.2.3-a..b`.

## [0.3.2] - 2026-08-28

### Fixed
- **A card from a subproject could not be moved on the parent project's board, and said only
  "the move could not be saved".** A board is not one project: a parent project's board carries
  its subprojects' issues and the global board carries everything, while the permission to move a
  card is checked where that card lives. The board decided draggability once, from the project it
  was being shown in, so every card on a parent's board was offered for dragging and the
  subproject ones bounced straight back. A subproject that has not enabled the agile module
  refuses even an administrator, because Redmine checks the module before it checks who is
  asking — which is why the refusal survived a look at the roles, where nothing is wrong. Each
  card now says for itself whether it may be moved, so one that would be refused is not offered,
  and a refusal that happens anyway names the project to go and look at. The backlog planner
  reaches into subprojects the same way and is fixed with it.
- **"The move could not be saved" was the answer to five different questions.** That sentence is
  the board's fallback for an answer it cannot read, and Redmine answers everything it refuses
  with an empty body for every format but HTML — so a missing *Edit agile board* permission, a
  session that had run out while the board sat open, a page whose CSRF token no longer matched,
  a card that had been deleted, and any unexpected server error all reached the user as the same
  sentence, none of them as the reason. It reads as a defect in the board every time, which is
  exactly how it gets reported. Each of those now answers in the board's own shape and says which
  one it is; anything unforeseen is logged in full and answered as such rather than left to
  Rails' HTML error page. Two related holes closed with it: a move whose saved answer the board
  then failed to display no longer puts the card back as though nothing had been written, and a
  saved board deleted while the page naming it was still open no longer sinks the move — which
  board is on screen only decides the cards a new rank is measured against. The backlog planner
  had all of this too and is fixed with it.
- **Editing a saved board could only rename it.** The edit form wrote the board's configuration
  out as hidden fields taken from the stored record, so the only things it could actually change
  were the name and the visibility — the filters, card fields, swimlanes, colouring, status
  columns and WIP limits went in and came back out untouched. Worse, the way in made that
  invisible: the board's Edit button was a plain link, so everything the user had just applied in
  the options panel was dropped on the way, and saving wrote the old configuration straight back
  over it. The form now renders the board's own options panel, so a saved board is edited with the
  controls it was created with, and Edit carries the panel along, so it opens the board as it is
  on screen rather than as it was last saved. The same applies to a saved backlog. Save and Edit
  are now submit buttons with a `formaction` rather than a link that rewrites the form from an
  inline handler, so the board page needs one less piece of inline script.

## [0.3.1] - 2026-08-27

### Changed
- **A move the workflow refuses now says which transition it refused, and what is open instead.**
  The board said "the workflow does not allow this status change", which leaves a user guessing
  whether they dropped the card in the wrong column, lack a permission, or hit a rule someone set
  deliberately — and leaves an administrator with nowhere to start looking. The message now names
  the tracker and both statuses, and under it the board lists the statuses that *are* open from
  where the card sits. Administrators also get a link straight into that tracker's workflow, which
  is offered to nobody else: they are the only ones who can change it and the only ones the page
  opens for. Both extras are built as elements in the browser, not as markup, so nothing the
  server sends is parsed as HTML.

## [0.3.0] - 2026-08-27

### Added
- **The current colour is spelled out beside the palette**, as a swatch with the colour's name and
  its hex code, and it follows what you click rather than what was last saved. Which of nineteen
  swatches carries the marker is not something to read a table by.

### Removed
- **Cards can no longer be coloured one issue at a time.** A board colours by what an issue *is* —
  its tracker, status, priority, project, assignee, or how its spent time compares to the estimate
  — and a colour set on a single issue is a note in a place nobody looks for one. The colour basis
  *Issue* is gone from the settings, the *Issue* tab is gone from the card colour screen, and the
  colour field is gone from the issue form. A migration deletes the rows that held those colours,
  which nothing can reach any more.

  The *Issue* tab was also the one screen in the plugin that could not survive a real
  installation: it listed every issue in the instance, each with the full palette, so on the
  installation this was raised from it would have rendered some 3.8 million form controls on one
  page.

### Fixed
- **The colour picker showed no colours.** 0.2.3 replaced the colour dropdowns with swatches, but
  neither screen that shows them loads the plugin's stylesheet — it is pulled in by the board, the
  backlog and the charts, and the card colour screen and the issue form are none of those. Without
  it the swatches were empty spans of no size and the radio buttons behind them were never hidden,
  so what was left was a row of radio buttons whose colours existed only in a hover title. The
  same change also moved the colour names out of the visible text, so the screen went from
  readable to unusable. Both screens now load the stylesheet, and each swatch carries its own
  colour, size and border inline, so it is a visible colour even on a page that fails to load a
  stylesheet at all.
- **On 0.2.3, opening an issue raised an error wherever boards coloured by issue.** The colour
  field on the issue form is drawn by a plugin helper, and Redmine switches off Rails' automatic
  helper inclusion, so a helper reaches only the controller of the same name — not Redmine's
  issues controller, where a hook rendered that field. It was fixed first and then removed with
  the rest of per-issue colouring, so what is left of it here is that issue pages work again on
  any setting.

## [0.2.3] - 2026-08-26

### Changed
- **Card colours are picked from the palette itself instead of from a list of colour names.** Both
  places that assign one — the administration screen and the colour field on an issue — offered a
  dropdown reading "Green", "Light green", "Turquoise", so the one thing you needed to see while
  choosing, the colour, was the one thing not shown. They now show the palette as the colours
  themselves, with the current one marked and a slashed swatch to clear it. Underneath they are
  still radio buttons, so the keyboard works as before and what gets posted is unchanged.
- **The palette has grown from 9 colours to 18** and is ordered by hue rather than by when each
  colour was added, so related shades sit together. The nine that existed keep their names and
  values, and anything already coloured keeps its colour. One exception: colouring a board by
  assignee derives the colour from the palette, so those cards change colour — nothing is stored
  for them, and the assignment was never meaningful, only stable.
- **The plugin has one entry in the administration menu, named after itself.** Its settings were
  reachable only through Administration → Plugins → Configure, while the one thing the plugin did
  put in the administration menu was the card colour screen — listed among Redmine's own areas as
  "Agile card colors", with nothing to say which plugin it belongs to or where the rest of the
  plugin is configured. There is now a single *expert Agile* entry leading to the settings, the
  same shape the helpdesk plugin uses, and the card colour screen is reached from the colour
  section of those settings. Nothing moved on the settings page itself, and the colour screen is
  unchanged and keeps its address.

### Fixed
- **The plugin's administration entry had no icon on Redmine 6 and newer.** It asked for the icon
  named "palette" from the plugin's own icon sprite, which this plugin never shipped — and an icon
  requested that way is not looked up in Redmine's core set, so nothing was drawn and the entry
  sat among the core ones as the only item without an icon. The plugin now ships a sprite, and a
  test fails if a menu entry asks for a symbol that is not in it.

## [0.2.2] - 2026-08-26

### Fixed
- **A move the workflow refused was still shown as done.** Dragging a card to a column the
  workflow does not allow reported the refusal — and then left the card lying in the target
  column, as though the board had accepted the move it had just called impossible. Only a reload
  put the card back, because the server never wrote anything. The card is now returned to the
  exact position it was picked up from, which is also what happens when a move is refused for any
  other reason. Whether a move is refused at all depends on the workflow of the user's role, so
  the same drag can be fine for one user and refused for another.
- **Any failed move reported a refused status change.** The message shown when a request never
  came back — a dropped connection, a server error, a response that was not the expected answer —
  was the workflow one on the board and "sprint or version not available" in the backlog planner,
  neither of which had anything to do with what actually went wrong. Those two remain what the
  server sends when it really does refuse a move; a request that got no answer now says so.

## [0.2.1] - 2026-08-19

### Fixed
- **Cards could not be reordered inside the "New" column.** A card dropped between two others
  jumped to the top of the column instead of staying where it was dropped, and only that column
  was affected. Ranks are created lazily — an issue nobody has dragged yet carries no rank at all
  and sorts, with every other unranked card, after the ranked ones in id order — and "New" is the
  column issues are created in, so it consists of nothing but unranked cards. Placing a card meant
  taking the midpoint of its two neighbours' ranks, and between two cards that have none there is
  no midpoint to take: the move was ranked as though the column were empty, which put the card
  first. The cards above the drop point are now given real ranks, in the order they are already
  displayed in, before the midpoint is taken. Only they are: a drop near the top of a column of
  thousands touches a handful of rows, not thousands — the cards below it are neither read nor
  rewritten, and keep their place.
  Columns that already hold dragged cards were unaffected and stay as they are.
- **Two cards dropped into the same spot could land on the same rank.** Anything dropped below the
  last ranked card in a column was ranked one step below that card, so a second drop into the same
  spot repeated the rank of the first and the order between them fell back to issue id. The rank
  is now measured against the whole column rather than the card above the drop point.

## [0.2.0] - 2026-08-14

### Security
- **A saved board or backlog could be opened by anyone who knew its id.** Both lookups resolved
  the id straight from the table, so a private board belonging to another user opened for any
  member of the project — its name and its whole filter set, though not issue data, which
  `Issue.visible` still gates. Both now resolve through `visible` and `global_or_on_project`, the
  scope the sidebar and the query controller already used.
- **A saved board or backlog stayed open after it stopped being visible.** The session carries
  only an id and outlives the query it points at, so an owner turning a shared board private, or a
  role losing the permission, had no effect until the viewer's session happened to end. The
  session restore now resolves through the same scope and falls back to a fresh board when the
  saved one is gone or no longer visible.

### Added

- **The backlog planner has the board's filter and options panel.** The backlog tab was the one
  agile screen without one: it built a throwaway query on every request, so it always showed every
  open issue of the project and nothing a user chose survived a page reload. It now carries the
  same panel the board does — Redmine's own filter widget, a collapsible *Options* fieldset with
  card fields and colouring, and Apply / Clear / Save — persisted in its own session key so
  coming back via the project menu shows the backlog as it was left. There is no status-column or
  WIP part: the planner deliberately ignores where an issue sits in the workflow.
- **Saved backlogs.** A backlog can be saved, edited and deleted like a board or a chart, and
  saved backlogs are listed in the agile sidebar, which the backlog tab now renders. They are
  `ExpertAgileBacklogQuery` rows in Redmine's `queries` table, visible through the
  `view_expert_agile_backlog` permission rather than the board's, and
  `ExpertAgileBacklogQueriesController` is the board's query controller pointed at that class —
  the same reuse the charts variant already uses. Saving needs `add_expert_agile_queries`, which
  lives in the `expert_agile` module, so a project running the backlog module alone can filter but
  not save.
- **Backlog cards show the fields the panel selects.** They were a fixed set of id, tracker,
  subject, status and story points; they now render the assignee and avatar, estimated hours, done
  ratio, the description excerpt and any selected column including custom fields, exactly as a
  board card does.
- **Screenshots in both READMEs.** `README.md` and `README.de.md` now open a *Screenshots* section
  covering the board with its sub-columns and WIP limits, swimlanes, the backlog planner, the
  sprint list, story points on the issue form, burndown, velocity, cumulative flow, the card
  colours screen and the plugin settings — so the plugin can be evaluated without installing it
  first. The images live in `docs/screenshots/{en,de}/` and, like the rest of `docs/`, are excluded
  from the release archives, so the installable package does not grow.
- **`scripts/seed_screenshot_demo.rb` and `scripts/teardown_screenshot_demo.rb`** build and remove
  the synthetic demo project the screenshots are taken from: five sprints across the
  open/active/closed lifecycle, ~130 issues with backdated status journals so the
  history-replaying charts have something to replay, story points, board positions, time entries,
  card colours and three saved boards. Unlike their helpdesk counterparts these scripts do write
  global state — story points and sprints are off by default and neither feature is visible
  otherwise — so the seed records every value and every row id it touches in an
  `expert_agile_screenshot_backup` setting and the teardown restores the instance from it.
  `RELABEL=de` renames the demo statuses between the English and the German capture pass, so both
  screenshot sets share one dataset. Both scripts refuse to run without `DEMO_STACK=1`: they boot
  under the official Redmine image, which runs in production mode, so `Rails.env` cannot tell a
  disposable database from a real one and the opt-in has to be typed.

### Fixed

- **A chart saved from its own screen was stored as a board.** `expert_agile_queries/new` and
  `edit` hardcoded the board's routes, so every variant of the query controller posted its form to
  `ExpertAgileQueriesController` regardless of which screen it came from. Where the shared form
  posts, and what it is titled, is now the controller's business. The charts variant had no Save
  link in the UI, so this only ever bit the API; the backlog would have hit it on the first click.
- **"Show future data on charts" did nothing.** The setting was declared, documented in the
  settings screen and read by `RedmineExpertAgile.chart_future_data?`, but no chart ever consulted
  it: every series was drawn to the end of the selected range, so a burndown looked at mid-sprint
  ran flat from today to the sprint end and a velocity chart showed empty buckets for weeks that
  have not happened. Measured series (`:actual`, `:total`, `:created`, `:closed`, `:trend`) now
  stop at today unless the setting is on, while the ideal line — a projection, not a measurement —
  still spans the whole range. An interval bucket that merely *contains* today is kept, because a
  week is legitimately partial on the day you look at it.
- **Cumulative flow bands were indistinguishable.** The band colour was a hue derived from the
  status's index among *all* of the instance's statuses, so on an installation with fifty statuses
  a six-band chart drew six neighbouring hues — six shades of the same pink, one on top of the
  other. The palette is now spread over the bands the chart actually draws, so the bands are as far
  apart on the colour wheel as they can be.
- **Untranslated column header on the card colours screen.** The table header called
  `l(:label_name)`, a key neither the plugin nor Redmine defines, so the admin screen rendered
  "Translation missing: en.label_name". It now uses Redmine's own `field_name`.
- **The documented test command ran the wrong plugin.** Both READMEs put `PLUGIN=` in front of
  `docker-compose … run`, where it stays a shell variable and never reaches the container — the
  service fell through to its default and the helpdesk suite ran instead, reporting a clean 417
  green tests while the agile suite was never executed. The command now passes `-e PLUGIN=…`.

## [0.1.9] - 2026-08-11

### Fixed

- **Backlog lanes overlapped each other.** The board's fixed 300px column width was written as an
  unscoped `.ea-cell` rule, and the backlog reuses that class — so every drop zone rendered 314px
  wide inside a 280px lane and spilled over its neighbour. The width now belongs to the board's
  table, and the plugin's boxes size with `border-box`.

### Changed

- **The backlog planner looks like a planning tool.** The sprint/version switch is a segmented
  control rather than two bare links. A sprint lane shows its status, its date range and the days
  left, so you can tell which sprint is running without leaving the page; a version lane shows its
  date. The unplanned column is dashed to mark it as the source rather than a target, lanes carry
  the same accent colour they have on the board, an empty lane says what to do with it, and each
  lane scrolls internally so a large backlog no longer makes the page thousands of pixels tall.

### Added

- Controller tests for the backlog planner, which had none: lane structure, exactly one drop
  target per lane, container ids, totals, the sprint metadata, module and permission gating, and
  planning an issue into and back out of a sprint.

## [0.1.8] - 2026-08-11

### Changed

- **The board options panel is compact.** Three stacked fieldsets — one of them Redmine's
  two-list-with-arrows column picker, about 400px tall on its own — are now a single panel of
  three side-by-side groups that wrap on narrow screens: card fields, appearance, and columns with
  their WIP limits. Opening the options costs 279px instead of pushing the board most of a screen
  down, and every setting is visible at once.
- **Card fields are a checkbox grid.** Ordering columns matters in a table and much less on a
  card, so the space the arrow picker spent on ordering now shows every available field, custom
  fields and description included, in two dense columns. Selections still post as `c[]`, so
  Redmine's own parameter handling is unchanged.

  Note this drops the ability to *order* card fields; they now follow Redmine's own column order.
- Status columns and their WIP limits are a three-column grid with closed statuses in italic, so
  the "done" column is easy to spot. Long field names carry a tooltip, and both scrollable lists
  fade at the bottom edge so a half-visible row reads as "more below" rather than as a glitch.

## [0.1.7] - 2026-08-11

### Fixed

- **Every issue page returned a 500.** The issue form hook asked a guard method that had never
  been written, so opening any issue — including clicking a card on the board — failed with
  `undefined method 'sprint_visible?'`. The guard now exists and shows the sprint selector only
  when sprints are switched on and the project has one to plan into.
- **The plugin's view hooks are now covered by tests that render Redmine's own pages** — issue
  show, edit, new, bulk edit and the issue list, with the module on and off and with sprints and
  story points enabled. The whole plugin suite passed throughout this outage because nothing had
  ever rendered a core page with the plugin loaded; a hook that breaks a core page is the one
  failure a plugin most needs to catch.

## [0.1.6] - 2026-08-11

### Added

- **More card fields.** Created and updated were already selectable; the card picker now also
  offers **time in status** — whole days since the issue last changed status, answered from one
  grouped journal query for the whole board rather than a lookup per card — and a **short excerpt
  of the description**, whose length is configurable in the plugin settings. Description is a
  block column in Redmine, so the options panel now exposes block columns the way Redmine's own
  query form does.
- The excerpt is plain text: HTML and wiki markup are stripped rather than rendered, because a
  card is a summary and full markup drags headings, tables and images into it. Descriptions
  ingested from email are mostly HTML, so this matters in practice.

### Fixed

- **A setting added in a later version never took effect on an existing installation.** Redmine
  hands back the stored settings hash wholesale once the settings form has been saved even once,
  so a newly declared key is simply absent and reads as nil — which for a numeric setting becomes
  0. The declared defaults are now merged underneath the stored values, so a stored value still
  wins (including a deliberately blank one) while new keys get their default. This is what made
  the description excerpt collapse to its 20-character floor.

## [0.1.5] - 2026-08-11

### Fixed

- **Swimlanes did not read as lanes.** Each lane was a table row with a narrow label cell on the
  left, so nothing tied the row together across the columns. A lane is now a band spanning the
  full width of the board, with the lane name and its own issue and story point totals. On a
  board wide enough to scroll, the lane name stays pinned while the columns move underneath it.
- **Every lane looked the same.** Lanes now carry an accent colour. A lane whose value can be
  coloured — a tracker, priority or status — uses that colour, so the band matches its cards and
  grouping by priority gives the expected calm-to-red ramp; anything else gets a stable palette
  entry derived from its id.

## [0.1.4] - 2026-08-10

### Added

- **Sidebar on the agile pages.** The board and the charts page now carry a sidebar in the same
  shape as Redmine's issue list: quick links between board, charts and backlog, the saved boards
  (or saved charts) split into "My queries" and shared ones, and the project's sprints with a
  link to create another. Switching between views is a single click.
- **Saved charts.** `ExpertAgileChartsQueriesController` — like the board's, its routes and
  permissions had existed since the first commit with no controller behind them. A chart's
  selection, unit, interval and date range are saved with it. It is the board's query controller
  pointed at a different class rather than a second copy.

### Fixed

- **Saving a chart was refused with 403.** Only `:index` was mapped for the charts-query
  controller, and `find_optional_project` authorises the controller/action pair — so every other
  action was denied by default rather than by intent.
- **The "save board" link went to the wrong route.** It pointed at the collection path, which is
  `#index` and simply redirects back to the board, silently discarding the configuration being
  saved. It now posts to the `new` action, as Redmine's own query form does.
- **Saved charts no longer appear among the saved boards.** `ExpertAgileChartsQuery` is a
  subclass of `ExpertAgileQuery`, so an unqualified lookup listed both; the sidebar filters on the
  exact type.

## [0.1.3] - 2026-08-10

### Fixed

- **Board options were lost on the next page load.** Statuses, WIP limits, swimlanes and the
  colour basis lived only in the URL, so setting a WIP maximum and then reloading — or simply
  returning to the board from the project menu — silently reverted everything. The board now
  remembers its configuration in the session, exactly as Redmine's own issue list does. Only what
  is needed to rebuild the board is stored, not the whole options blob.
- **Anyone able to save a board could edit and delete other people's private boards.**
  `editable_by?` checked only the "save boards" permission and ignored ownership entirely. It now
  mirrors Redmine's own rule: your own boards are yours, public project boards need the manage
  permission, and global boards stay admin-only.
- **Saving a board never worked**: the controller assigned `safe_attributes`, which `Query` does
  not implement, so creating one raised. Name, description and visibility are now assigned
  explicitly, and visibility is only assignable with the manage permission — a user without it
  gets a private board rather than a public one, matching Redmine.

### Changed

- Board display state is session-backed, but what a **move** is permitted to do still comes only
  from the request and the issue's own workflow — never from the session.

## [0.1.2] - 2026-08-10

### Added

- **Board options panel.** The board now carries the same collapsible filter and options panel as
  every other Redmine list, so a board is configured where it is used rather than only in the
  global settings. It offers Redmine's own filter widget, and lets you choose which statuses
  become columns (closed ones included, for the "done" column), per-column WIP limits, the
  swimlane field, the colour basis, whether to show the assignee's avatar, and which fields appear
  on the cards.
- **Card fields are the query's own columns**, so anything Redmine can show in the issue list —
  including custom fields — can be put on a card, rendered by Redmine's own column formatting.
- **Saved boards.** `ExpertAgileQueriesController` was declared in the routes and permissions from
  the start but had never been written, so saving a board 404'd. Boards can now be saved, edited
  and deleted, private or public according to the agile permissions.
- **Assignee avatars on cards**, on by default and switchable per board.

### Fixed

- **Setting a WIP limit crashed the board with a 500.** `ActionController::Parameters` is not a
  Hash and does not implement `each_with_object`; the model tests passed plain hashes and never
  exercised a real request. The setters now accept both, and the options panel is covered by
  controller tests that go through actual request parameters.

## [0.1.1] - 2026-08-10

### Fixed

- **The board showed every open status in the instance, not the project's own.** On a real
  installation that meant 37 columns of which 3 were used, each squeezed to about 27 pixels wide,
  with card text wrapping one character per line. Columns now come from Redmine's
  `Project#rolled_up_statuses` — the statuses the project's trackers can actually reach.
- **Cards were never coloured unless an administrator had assigned every colour by hand.**
  Choosing a colour basis appeared to do nothing. A container with no explicit colour now falls
  back to a stable palette entry derived from its id, so a board is colour-coded immediately;
  an explicit colour still wins. Colouring *by issue* deliberately keeps no fallback, since there
  the point is that only marked issues stand out.
- **Priorities are coloured on a semantic ramp** (calm to red) derived from their position in the
  enumeration, rather than an arbitrary palette entry, so "urgent" actually looks urgent.
- **Card text overflowed and columns were uneven.** Long subjects, URLs and compound words now
  break inside the card, subjects clamp to three lines, and every column is pinned to the same
  width with the board scrolling sideways instead of squeezing.
- **The backlog planner had no menu entry**, its cards were not coloured like the board's, and a
  project with no sprints showed an empty page with no explanation. It now appears in the project
  menu, colours cards consistently, and offers to create the first sprint.
- **Column headers are tinted by status** when status colours are enabled.
- **Two chart labels rendered as "Translation missing"** — the date range used Redmine core keys
  that do not exist in the German locale. The charts page also highlighted the board's menu item
  instead of its own.

### Changed

- Card and column styling reworked: larger columns, clearer card hierarchy, status and story
  point chips, hover states.

## [0.1.0] - 2026-08-10

### Added

- **Plugin skeleton.** Registration, plugin settings with a declared default for
  every key, the `expert_agile` and `expert_agile_backlog` project modules with
  their permissions, the schema (`expert_agile_data`, `expert_agile_sprints`,
  `expert_agile_colors`), routes, English and German locales, and the CI,
  Docker smoke-test and release workflows.
- **Story points.** A story point value per issue, stored in `expert_agile_data` rather than as
  a custom field. The field appears on the issue form, in the issue attribute table and in the
  bulk edit form, and is offered either as a configurable value list (modified Fibonacci by
  default) or as free numeric entry. It can be restricted to selected trackers. Parent issues
  additionally show the total across their subtree, and "not estimated" stays distinguishable
  from "estimated as zero".
- **Story points on the issue list.** A sortable `story_points` column and an integer filter on
  the core issue query. Issues with no agile data row correctly count as having no story points,
  so `is not` and `none` include them instead of silently dropping them.

- **Saved agile boards.** `ExpertAgileQuery` subclasses Redmine's own `IssueQuery`, so every
  issue filter, column, visibility rule and project scope applies to a board unchanged, and a
  saved board is a single row in the `queries` table with no extra schema. The board's own
  settings — visible status columns, WIP limits, colour basis, swimlane field, card fields, board
  type, sprint and backlog flags — ride in the serialized options, with typed accessors so the
  stored shape lives in one place. WIP limits are stored as integer pairs rather than a
  `"2-7"` string that has to be re-parsed on every render.
- **Board columns and swimlanes.** Columns are plain `BoardColumn` value objects carrying issue
  count, estimated hours, story points and WIP state; statuses sharing a `Prefix:` naming prefix
  expose a `path` for sub-column headers. Swimlanes reuse Redmine's grouping and are derived from
  the loaded cards, so a lane only appears when it holds one. The whole board is built from a
  single issue load, and a board that hits its item cap reports it rather than looking complete.

- **The board itself.** Columns from issue statuses, drag & drop between and within columns,
  swimlanes, sub-column headers from a shared `Prefix:` status naming, advisory WIP limits, card
  tooltips, and a project menu entry next to the Gantt chart. Card markup contains no inline
  script and no inline event handlers, and the board reads its configuration from a JSON island,
  so it works under a `script-src 'self'` content security policy.
- **Server-computed fractional card ranks.** A move sends only the dragged card and its two
  neighbours; the server computes the midpoint and writes exactly one row, inside the same
  transaction as the issue save. Concurrent drags in the same column no longer overwrite each
  other, and dragging inside a column that is paginated no longer reorders the cards below the
  fold. When repeated drops into one gap exhaust the available precision the column is re-spread
  automatically.
- **Explicit workflow enforcement on the board.** A move to a status the workflow forbids is
  rejected with a specific error and changes nothing, rather than being inferred from an
  attribute assignment that silently did not stick.

- **Card colours.** Cards can be coloured by tracker, priority, status, project, assignee, spent
  time, or per issue, from a closed nine-colour palette chosen so the card text stays readable.
  Colours for trackers, priorities and statuses are managed from a new admin screen; per-issue
  colours appear on the issue form when a board colours by issue. Colour support is a concern
  included into the five models that can be coloured, not mixed into `ActiveRecord::Base`, and the
  admin screen resolves its target class through a whitelist rather than constantizing a request
  parameter.

- **Sprints.** A first-class sprint with a name, description, start and end date, an
  open/active/closed lifecycle and Version-style sharing across a project tree. Activating a
  sprint stands the project's other active sprint down, a sprint cannot be closed while it still
  holds open issues, and overlapping sprints are rejected unless explicitly allowed. Sprints are
  managed from a project settings tab and a full CRUD screen, assignable from the issue form,
  and exposed over the REST API. Deleting a sprint unassigns its issues rather than deleting
  them. Sprint changes are written into the issue's own journal, so a re-plan shows up in the
  issue history alongside the other changes of that edit.

- **Backlog planner.** A separate planning view, behind its own `expert Agile Backlog` module,
  showing an unplanned backlog alongside one lane per sprint or per version. Issues are dragged
  into a lane with the same server-computed ranking the board uses, lane totals update in place,
  and the backlog can be searched by subject or issue id. Planning into sprints and into versions
  is one parameterised query rather than two near-identical ones, and the drag & drop behaviour is
  the same implementation as the board's. A container id that the project may not plan into is
  rejected, so a crafted request cannot move an issue into an unrelated project's sprint.

- **Charts.** Burndown, burnup, cumulative flow, velocity and cycle time, in issues, hours or
  story points, over a day, week or month interval. Historical state is reconstructed from one
  query over the journals, projected in a single pass into a per-issue timeline and answered by
  binary search, so the cost is proportional to the number of journal entries rather than to
  dates x issues x journals. Computed series are cached on a fingerprint of everything that could
  change them. The item cap applies only to the charts that actually replay history; the counting
  charts are unbounded because they are cheap. Chart.js is vendored with the plugin rather than
  borrowed from another plugin's asset directory, and dates are converted to the reader's own
  timezone so a chart is not off by one for anyone east of UTC.

- **REST API.** Agile data per issue is readable *and writable* — story points and sprint
  assignment can be set directly rather than only through nested attributes on the issue endpoint
  — plus full sprint CRUD. A sprint id is resolved against the sprints the issue's project may
  actually plan into, so a foreign id is rejected instead of written in. Board rank is
  deliberately read-only: ranks are computed by the server from a card's neighbours, and letting a
  client post one would reintroduce the concurrency problem the design avoids. Documented in
  `API.md`.

### Fixed

- **Core method wrapping no longer recurses infinitely** when RedmineUP plugins are installed.
  `IssueQuery#available_columns`, `#initialize_available_filters` and
  `IssuesController#parse_params_for_bulk_update` are wrapped by UnboundMethod capture instead of
  `prepend` + `super`: those plugins patch the same methods with `alias_method` pairs, which
  captures a prepended method as its own "original" and dies with `SystemStackError` on the first
  query.
