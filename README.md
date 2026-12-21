# redmine_expert_agile

> 🇬🇧 English version · [Deutsche Version](README.de.md)

Agile boards for Redmine: a Kanban/Scrum board built on Redmine's own query system, story
points, sprints with a backlog planner, and charts.

Requires **Redmine 5.0 or newer**. Licensed under the **GPL-2.0-or-later** (see [LICENSE](LICENSE)).

## Contents

- [Features](#features)
- [Screenshots](#screenshots)
- [REST API](API.md)
- [Languages](#languages)
- [Installation](#installation)
- [Configuration](#configuration)
- [Permissions](#permissions)
- [Development](#development)
- [License](#license)
- [Third-party components](#third-party-components)

## Features

- **Board** — columns from issue statuses, drag & drop, swimlanes, advisory WIP limits,
  configurable card fields, sub-columns via a shared status name prefix, and saved boards. Boards
  are Redmine queries, so every filter, grouping and visibility rule you already know applies.
- **Story points** — stored per issue, offered as a configurable value list (modified Fibonacci
  by default), restrictable to selected trackers, available as an issue list column and filter.
- **Sprints** — a first-class entity with start and end dates, an open/active/closed lifecycle,
  and Version-style sharing across a project tree. Redmine versions remain usable for planning
  alongside sprints. A board can be narrowed to one sprint, or follow whichever sprint is active.
- **Backlog planner** — drag issues into sprints or versions from a dedicated planning view, with
  the same filters, card fields and saved queries as the board.
- **Charts** — burndown, burnup, velocity, cumulative flow and cycle time, in issues, hours or
  story points.
- **Colors** — cards coloured by tracker, priority, status, assignee, project or spent time.
  Any colour can be picked, with 18 palette shades offered as swatches.
- **REST API** — read *and* write agile data (story points, sprint assignment) plus sprint CRUD.

### Design notes

A few deliberate differences from comparable plugins, because they affect correctness:

- **Board positions are fractional decimals computed on the server.** A move sends only the
  dragged card and its two neighbours, and writes one row. Re-indexing a whole column in the
  browser corrupts ordering when two people drag at once, and silently reorders against cards
  that are paginated out of view.
- **Chart history is reconstructed in a single pass** over one `journal_details` query and
  cached, rather than re-scanning every issue's journals once per date.
- **No inline JavaScript.** Views render markup; data reaches the browser through a JSON island.
  The board works under a `script-src 'self'` content security policy.
- **No global monkeypatching** of `ActiveRecord::Base` or `ApplicationController`.

## Screenshots

All screenshots show a demo project with synthetic data, built by
`scripts/seed_screenshot_demo.rb`.

### Board

Columns are issue statuses and cards are dragged between them. Statuses sharing a prefix —
`Dev: Review` and `Dev: Test` — are merged under one header, and a column over its WIP limit
flags itself.

Picking a card up marks every column at once: green where the workflow lets that card go,
striped where it does not. The answer is per card — tracker, current status, your roles, whether
you are its author or assignee, open subtasks and blocking issues all count — and it is the same
check the server enforces the move with, so a column marked allowed is never refused for workflow
reasons. A blocked column does not accept the drop at all, and a drag that is cancelled puts the
card back where it was. What the workflow cannot know in advance, such as a field it requires in
the new status, is still refused after the drop, with the reason.

![Agile board with five status columns: To do, In Progress, a merged Dev header spanning the
Review and Test sub-columns, and Done. Each column header carries its card count and WIP limit,
Review is highlighted for holding five cards against a limit of four, and the cards show issue
id, tracker, epic badge, subject, assignee, story points and percent done; a story in progress
counts its subtasks, and each subtask card names its story](docs/screenshots/en/01-board.png)

Swimlanes group the board by a record the issues belong to: project, tracker, status, priority,
author, assignee, category or target version. The same board can be read per assignee, per tracker
or per priority.

Dropping a card into another lane sets that field, for the four a drag may change: assignee (hand
the card over), priority, category and target version. It is the same edit the issue form makes,
with the same rules: the right to edit the issue, fields the workflow makes read-only, and the
issue's own validation (a category of its project, a version it may be planned into). A drop that
changes both lane and column is saved as one change or refused as one. Lanes by project, tracker,
status or author are for reading only: other lanes are blocked while a card is dragged.

A board carries its subprojects' issues, and the global board (*Agile board* in the application
menu) carries everything — so whether a
card may be dragged is a question about that card's own project, not about the one whose board is
on screen. A card from a project where you may not move cards is shown but not draggable.

Right-clicking a card, its number and subject included, opens Redmine's issue context menu, the
same one the issue list has; the actions button (⋯) on the card opens it from the keyboard or on a
touch screen. Links on the card to other issues (epic, story, subtasks) keep the browser's own
menu. It offers what you
may do with that issue under your roles and the workflow: status, tracker, priority, target
version, assignee, category, % done and custom fields, as well as edit, copy, log time and delete.
Ctrl-click or Shift-click selects several cards for one change. A field changed from the menu is
saved like a bulk edit in the issue list, and the board redraws in place without losing its
scroll position: a card whose status changed moves to its new column, and one that no longer
matches the board's filters leaves it. When Redmine refuses the change, the board says why.

A board worth keeping is saved from the options panel and reopened from the sidebar. Editing a
saved board opens the same panel it was created with, so its filters, card fields, swimlanes,
colouring, status columns and WIP limits can all be changed — and Edit takes whatever is currently
applied along with it, so it opens the board as it is on screen rather than as it was last saved.

Under **Columns and WIP limits**, the up/down buttons reorder the status columns before saving.
The order applies only to that board, and **Reset column order** restores Redmine's order.
Statuses with a shared prefix, such as `Dev: Review` and `Dev: Test`, share a header only while
they are next to each other.

![The same board grouped into swimlanes by assignee: one labelled band per team member plus a
band for unassigned issues, each spanning all five status columns](docs/screenshots/en/02-board-swimlanes.png)

### Story points

Story points are a column of the plugin's own table, not a custom field, and are offered as a
fixed scale on the issue form next to the sprint the issue belongs to.

![Issue form showing Redmine's own attribute fields above two fields added by the plugin: a Story
points dropdown set to 2 and a Sprint dropdown set to Sprint 24](docs/screenshots/en/05-story-points.png)

Redmine's bulk edit form offers both fields as well, with *(no change)* and *none* like core's
own: several issues get the same estimate, or are planned into a sprint, moved to another one or
taken out of theirs in one go. The sprint list holds the sprints every selected issue's project
can plan into, as core does with target versions.

### Epics

Epics group stories the way Jira does, on top of Redmine's own subtask tree. Pick the epic
trackers in the plugin settings (*Epics*); an issue then belongs to the nearest epic above it, so
an epic's stories are its subtasks and their subtasks belong to it as well. The **Epic**
card field, one of the default card fields, shows every card's epic on the board and in the backlog
as a coloured badge, one colour per epic. The epics themselves stay off the board unless *Hide epics on the board* is
switched off in the board options. Group the board by *Epic* for one swimlane per epic; dropping a story into another epic's lane
moves it there. In the backlog planner, *Epics* plans stories into epics the same way.
Every epic lane and the epic's issue page show its progress. The *Subtasks* card field folds a story's subtasks out on its card,
and the *Epics* tab shows each epic with its stories and subtasks as a tree.

The **Epic** filter narrows the board, the backlog planner, the charts and Redmine's issue list to
the issues of one or more epics — everything below them, including the stories of a nested epic,
just as the progress bar counts them — or to issues with any epic or none. It offers the open
epics of the project and its subprojects; on a cross-project issue list, every open epic you may
see. On the planner's *Epics* tab, filtering to some epics also leaves only their lanes (and those
of epics nested in them); *any* and *none* keep every lane as a drop target.

Sorted by *Parent task*, **Redmine's issue list shows the epic tree**: each epic row is tinted in
the epic's colour (the same as its badge on the board), shows how many of its issues are done and
folds its rows away with the arrow before its subject. *Collapse all epics* folds every epic at
once, and the browser remembers what is folded. Tree lines replace the indent arrows, and every
issue below an epic carries a bar in that epic's colour — also when a filter leaves the epic itself
off the list. A list in any other order, or grouped, stays as Redmine draws it.

Projects with the Agile board or the backlog planner and an epic tracker get an **Epic views**
section in the issue sidebar. *Epics and stories* opens the issue list with every status, sorted by
parent task, with the Tracker, Status, Subject, Assignee, Sprint and % done columns. It is a link,
not a saved query: there is nothing to set up, and projects that plan without epics do not see it.
Adjust the list and save it as a query of your own if you like.

In the same projects, the **issue form** gets an **Epic** picker right under *Parent task*. It
lists the open epics of the project and its subprojects with their colour and progress, finds one
by title or number as you type and offers *No epic* at the top. Picking an epic fills in *Parent
task*, so saving, permissions and the history work as before; like that field, it needs the
*Manage subtasks* permission. A subtask of a story shows its epic without a choice: it belongs to
the epic through the story, so change the parent task to move it. Epics themselves get no picker.
On an epic's own page, **Add Story** (named after the tracker) beside its progress opens the form
with the epic as parent task and the project's first tracker that is no epic tracker — Redmine's
*Add* under *Subtasks* starts with the epic's own tracker instead. It returns to the epic.

![New issue form with the Epic picker open under Parent task: a search field, "No epic" and the
project's open epics, each with its colour, number and a progress bar with the issues done, such
as 6/18](docs/screenshots/en/19-issue-form-epic-picker.png)

![Redmine's issue list opened from "Epics and stories" in the Epic views sidebar section: each epic
row tinted in its colour with "Issues done: 6/16" beside its subject, its stories and their tasks
beneath it on tree lines with a bar in the epic's colour, and the last epic folded away. "Collapse
all epics" sits above the list](docs/screenshots/en/17-issue-list-epics.png)

![Sprint board grouped by epic: one swimlane per epic, headed by the epic's progress bar, and a
last lane for issues without an epic. A story in progress shows "Subtasks done: 1/3", and its
subtasks sit in their own columns](docs/screenshots/en/12-board-epics.png)

![Epics tab: each epic with its status, a progress bar and the issues and story points done,
above a table of its stories; a story's subtasks are indented beneath it](docs/screenshots/en/13-epics.png)

![Backlog planner on the Epics tab: stories without an epic on the left, one lane per open epic
beside it, each headed by its issue count, story point total and progress; every card carries its
epic badge](docs/screenshots/en/14-backlog-epics.png)

### Sprints

Sprints are dated containers with their own lifecycle — open, active, closed — managed in the
project settings. A project runs one active sprint at a time.

![Sprints tab in the project settings listing five sprints with their status, start and due date:
one active, one open and three closed](docs/screenshots/en/04-sprints.png)

Click a sprint name in the **Sprints** section of the project sidebar to open its board. The sidebar highlights the sprint being viewed, and an **Active**
badge marks the running sprint independently. The pencil next to the name opens
the editor for users who can manage sprints.

Switching sprints from the board sidebar keeps the filters, status columns,
card fields, and other options currently on screen. On a saved board, the
switch affects only the current view and does not change the saved settings.

You can also use the **Sprint** selector in the board's options panel: pick one
sprint, or *Active sprint* to follow whichever sprint is running, so a saved
sprint board never has to be re-pointed when the next iteration starts.
Columns, counts and totals then cover only that sprint's issues. The same works
from a link — `…/expert_agile/board?set_filter=1&sprint_id=41`
or `sprint_id=active`. Only sprints the project may plan into are accepted; any
other id, or *Active sprint* while none is running, shows an empty board rather
than every issue.

![Board options opened above the sprint board: card fields, appearance settings with the Sprint
selector set to "Active sprint (follows automatically)", and the status columns with their WIP
limits](docs/screenshots/en/11-sprint-board.png)

The issue list knows the sprint too: a **Sprint** filter (a sprint, *Active sprint*, any or none)
and a **Sprint** column that sorts, groups and exports to CSV.

![Redmine's issue list filtered to open stories in the active sprint and the next one, grouped by
the Sprint column into Sprint 24 and Sprint 25, with a Story points column](docs/screenshots/en/16-issue-list-sprint.png)

The **issue page** names the sprint as well, read-only and with its status, for example
*Sprint 24 (Active)*, wherever sprints are on and the project uses the board or the planner. A
sprint the reader may not see is shown as *(sprint not available)*, as in the list.

At the end of an iteration, **Complete sprint** (sprint list or the sprint's lane in the planner)
moves the open issues to the next sprint, the backlog or a new sprint, closes the sprint and can make
the target the active one — in one step.

![Complete sprint page: how many issues are done and still open with their story points, the
open issues listed, and the choice between the next sprint, the backlog or a new sprint with a
suggested name and dates, plus "Make the target sprint the active one"](docs/screenshots/en/15-sprint-complete.png)

### Backlog planner

The planner puts the unplanned backlog next to the sprints it can be dragged into, each lane
totalling its issue count and story points. A second tab plans into Redmine versions instead.

It carries the same filter and options panel as the board: Redmine's own filter widget, the card
fields and colouring, and Apply / Clear / Save. What is applied is kept in the session, so coming
back to the planner shows it as it was left, and a planner worth keeping can be saved and reopened
from the sidebar. There are no status columns or WIP limits here — the planner ignores where an
issue sits in the workflow, since an issue is planned or it is not.

![Backlog planner with a Sprints and a Versions tab: a Backlog lane on the left and one lane per
available sprint beside it, each headed by its issue count, story point total, date range and
days remaining](docs/screenshots/en/03-backlog.png)

**Sprint descriptions.** *Show sprint descriptions* in the options panel puts each sprint's
description under its lane header, plain text with its line breaks. It is off until switched on,
and kept like the other options: in the session and in a saved planner.

**Epic panel.** While epics are on, the *Sprints* and *Versions* tabs show the project's open epics
in a panel beside the lanes, each with its colour and progress. Clicking an epic narrows the
planner to it — the entry sets the *Epic* filter, so the lanes, their totals and everything else
on the page follow — *Without epic* shows the issues that belong to none, and a second click or
*All issues* lifts the filter again. Drop a card onto an epic to hang the issue under it, or onto
*Without epic* to take it out of its epic; the card stays in its sprint or version, and leaves the
screen only if it no longer passes the filter. It is the change the *Epics* tab makes, with the
same checks: the right to manage subtasks, and a story's subtask or an epic is refused by name.
As on the board, the epics themselves are not cards here, since the panel lists them; *Hide epics as
cards* in the options brings them back, for instance to drag an epic into a version.

**Columns or list.** *Columns* is the layout above. *List* stacks the lanes at full width, the
sprints first and the backlog last, with one row per issue, which reads better with long subjects.
Each lane folds down to its header with the arrow before its name, and a card dropped on a folded
lane's header lands at its end. The switch sits beside *Sprints / Versions / Epics*; the choice
stays for the session and is saved with a planner. Which layout a planner starts in is the plugin
setting *Default planner layout* (columns unless changed).

As on the board, a right click on a card, or its ⋯ button, opens **Redmine's own issue context
menu** — status, assignee, version and the rest, with the same permissions as in the issue list —
and the planner redraws in place after a change.

![Backlog planner in the list layout: the epic panel on the left with each epic's colour and
progress; Sprint 24 folded to its header, Sprint 25 and the backlog below it at full width with one
row per issue — number, tracker, subject, epic badge, status, assignee, story
points](docs/screenshots/en/18-backlog-epic-panel.png)

### Charts

Burndown and burnup replay the issue history from the journals. Measured lines stop at today; the
ideal line runs to the end of the range.

![Burndown chart over a sprint in story points: the remaining line descends from about 165 points
and stops at today, above a dashed grey ideal line falling to zero at the sprint
end](docs/screenshots/en/06-chart-burndown.png)

![Velocity chart as grouped bars per week, comparing issues created against issues closed over
the last sixty days](docs/screenshots/en/07-chart-velocity.png)

![Cumulative flow chart: seven stacked bands, one per issue status, growing over sixty days from
five to a hundred and twenty-five issues](docs/screenshots/en/08-chart-cumulative-flow.png)

### Colours

Cards take their colour from their tracker, status, priority, assignee, project or spent-time
ratio — from what an issue is, never one issue at a time. The mapping is administered centrally.

Each colour is picked with a [Coloris](https://coloris.js.org/) picker: a colour area, a hue
slider and a hex field, with the plugin's 18 palette shades offered as swatches. Any colour works.
A card shows it as its left border and a faint tint of it as its background, which keeps the
card's text readable on whatever was picked: pale on a light theme, dark on a dark one. Anything
without a colour of its own (assignees, and trackers or statuses nobody has coloured yet) still
gets a stable palette shade.

![Card colours administration screen, Status tab: each status beside a hex field showing its
colour, with the picker open on In Progress — colour area, hue slider, the hex value and eighteen
palette swatches](docs/screenshots/en/09-card-colors.png)

**Dark themes.** On Redmine 7 the board, the backlog planner and the epic pages take their colours
from core's Open Color variables (`--oc-white`, `--oc-gray-0` … `--oc-gray-9`), as Redmine's own
pages do, so a theme that redefines them for a dark look or a dark mode gets a dark board as well.
A theme that restyles Redmine's pages by selector alone, without those variables, leaves the board
light, with dark text so it stays readable. Redmine 5.x and 6.x have no such variables; there the
board keeps its own light colours and dark text.

### Configuration

![Plugin settings with six sections — Board, Colors, Estimates, Epics, Sprints and Charts —
holding the default card fields, board item limit, colour base, estimation unit, story point
scale, epic trackers, sprint switches and chart defaults](docs/screenshots/en/10-settings.png)

The REST API has no screen of its own — see [API.md](API.md).

## Languages

The user interface ships in English, German, Spanish, French, Italian, Polish and Portuguese (`en`, `de`,
`es`, `fr`, `it`, `pl`, `pt`, `pt-BR`). Redmine shows each user the language set in their account, or the
default language under *Administration » Settings » Display*; for any other language it falls back
to English. This documentation is kept in English and German.

Corrections from native speakers are welcome as a pull request on `config/locales/<language>.yml`.
`test/unit/locale_files_test.rb` checks that every language has every key of `en.yml`, in the same
order and with the same `%{…}` placeholders.

## Installation

```bash
cd /path/to/redmine/plugins
git clone https://github.com/expertZentrale/redmine_expert_agile.git
cd /path/to/redmine
bundle exec rake redmine:plugins:migrate NAME=redmine_expert_agile RAILS_ENV=production
```

Restart Redmine, then enable the **expert Agile** module (and optionally **expert Agile
Backlog**) per project under *Project settings → Modules*.

Alternatively, download a release archive from the
[Releases page](https://github.com/expertZentrale/redmine_expert_agile/releases) and unpack it
into `plugins/`.

### Running alongside RedmineUP Agile

All classes, tables and routes are prefixed, so both plugins can be installed at once. However,
both patch `Issue#safe_attributes=`, `IssueQuery` and `ProjectsHelper#project_settings_tabs`, and
RedmineUP uses `alias_method` pairs — **enabling both on the same project is not supported.**
Migrate a project by disabling one module and enabling the other.

## Configuration

*Administration → Plugins → Redmine expert Agile*. Settings are grouped into Board, Colors,
Estimates, Sprints and Charts. Every key ships with a default, so a fresh install is immediately
usable.

Two worth knowing:

- **Board item limit** (default 500) caps how many issues one board render loads.
- **Chart item limit** (default 1000) and **chart cache duration** (default 60 minutes) bound the
  cost of every chart. A chart over more issues than the limit says so instead of drawing.

## Permissions

Granted per role under *Administration → Roles and permissions*.

| Module | Permission | Allows |
| --- | --- | --- |
| expert Agile | View agile board | Open the board, read cards |
| expert Agile | Edit agile board | Drag & drop, create and edit cards |
| expert Agile | Save agile boards | Create private saved boards |
| expert Agile | Manage public agile boards | Create and edit public saved boards |
| expert Agile | View agile charts | Open the charts page |
| expert Agile | Manage sprints | Create, edit and close sprints |
| expert Agile Backlog | View backlog | Open the backlog planner |
| expert Agile Backlog | Manage backlog | Plan issues into sprints, versions and epics, also the sprint field on the issue form and in bulk edit |

## Development

See [CLAUDE.md](CLAUDE.md) for the full development guide. In short, from the parent
`redmine-expert` repository root:

```bash
# Start the local stack (Redmine on :3000)
docker-compose -f docker-compose.yml up --build

# Run the plugin test suite. The plugin name has to travel as -e: a shell variable
# never reaches the container, and the service then silently tests its default plugin.
docker-compose -f docker-compose.yml --profile test run --build --rm \
  -e PLUGIN=redmine_expert_agile redmine-test
```

Inside a Redmine environment:

```bash
bundle exec rake redmine:plugins:test NAME=redmine_expert_agile RAILS_ENV=test
```

For testing moves by hand, `scripts/seed_board_workflow_demo.rb` builds projects with restrictive,
role-dependent workflows (author- and assignee-only transitions, a group assignee, read-only and
required fields, an unclosable parent and a blocked issue) and one saved board per field the
installation offers as a swimlane. It runs on the disposable screenshots stack and prints the
transition matrix each demo user should see; `scripts/teardown_board_workflow_demo.rb` removes it
all again:

```bash
docker-compose -f docker-compose.screenshots.yml --profile seed run --build --rm \
  -e DEMO_STACK=1 -e DEMO_PASSWORD=... redmine-seed \
  rails runner plugins/redmine_expert_agile/scripts/seed_board_workflow_demo.rb
```

## License

GPL-2.0-or-later. This plugin is an independent implementation and contains no code from any
other agile plugin.

## Third-party components

The plugin bundles the following components under their own licenses. Their license banners are
kept intact in the shipped files.

| Component | Version | License | Copyright | Path |
|-----------|---------|---------|-----------|------|
| [Chart.js](https://www.chartjs.org) | 4.4.7 | MIT | © 2024 Chart.js Contributors | `assets/javascripts/chart.umd.min.js` |
| [@kurkle/color](https://github.com/kurkle/color) | 0.3.2 | MIT | © 2023 Jukka Kurkela | bundled inside `assets/javascripts/chart.umd.min.js` |
| [Coloris](https://coloris.js.org) | 0.25.0 | MIT | © 2021 Momo Bassit | `assets/javascripts/coloris.min.js`, `assets/stylesheets/coloris.min.css` |

They are served locally from the plugin's assets — no CDN request is made at runtime. Chart.js is
only loaded on the charts page, Coloris only on the colour settings page.

<details>
<summary>MIT License — applies to all three components, each with its copyright line above</summary>

```text
Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

</details>
