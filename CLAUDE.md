# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A **Redmine plugin** (`redmine_expert_agile`) providing agile boards: a Kanban/Scrum board
built on Redmine's own query system, story points, sprints with a backlog planner, and
burndown / burnup / velocity / cumulative-flow / cycle-time charts. Requires Redmine 5.0+.

It is an **independent replacement for RedmineUP Agile PRO** (`plugins/redmine_agile`, GPLv3,
paid per-server licence). That plugin served as a reference for behaviour only — no code was
copied, and this plugin is GPL-2.0-or-later like its siblings.

This plugin is developed **inside the parent `redmine-expert` deployment repo** (two levels up,
`../../`), which packages plugins, themes and Docker/Kubernetes config. **This repo is NOT a
Redmine checkout** — there is no Gemfile, `rake`, or `config/database.yml` at `../../`. Base
Redmine is supplied by a Docker image; the app only exists inside the running container
(`/usr/src/redmine`), so host-level `bundle exec rake` does not work.

**Naming policy: "expert" is the company name and is always lowercase in user-facing text** —
the plugin name, i18n values, menu captions, README and CHANGELOG. Never "Expert", not even at
the start of a sentence or label. Code identifiers keep normal casing (`ExpertAgileQuery`,
`RedmineExpertAgile`, `expert_agile_data`).

**Language policy:** **code comments are English**. **i18n covers eight languages**
(`config/locales/{en,de,es,fr,it,pl,pt,pt-BR}.yml`, kept key-for-key and line-for-line in sync with
`en.yml`, the source; `test/unit/locale_files_test.rb` enforces it). Every new or changed key goes
into all eight files in the same change: write en and de, then translate the rest from en using the
terms Redmine core uses in that language. The production UI is German. Docs are **English-first with a German mirror kept in sync**: `README.md` (EN) /
`README.de.md` (DE), and `CHANGELOG.md` (EN, authoritative — release notes are generated from
it) / `CHANGELOG.de.md` (DE).

## Hard rules

- **Every `app/` and table name is prefixed `expert_agile_` / `ExpertAgile`.** RedmineUP's
  `redmine_agile` is installed alongside and **every plugin's `app/` shares one Zeitwerk
  autoload path**: a duplicate basename means only the first on the path ever loads and the
  second silently does not exist (`NoMethodError`, not `NameError`). Before adding a file under
  `app/`, check `ls ../redmine_agile/app/<dir>` for the same basename.
- **Zeitwerk derives constants with the default inflector** — no acronym casing in filenames.
- **Never use `docker exec`** to run commands inside a running container (hard project rule, see
  parent `README.md`). `docker-compose` itself is fine.
- **Patches are applied directly at the bottom of `init.rb`**, guarded so they run once — *not*
  via `Rails.configuration.to_prepare`. Redmine runs `init.rb` inside a `to_prepare` callback, so
  a nested registration would never fire in production.
- **Never wrap a core method with `prepend` + `super` if another installed plugin aliases it.**
  Use **UnboundMethod capture** instead (`original = base.instance_method(:foo)`, then
  `define_method` a replacement calling `original.bind(self).call`), as
  `lib/redmine_expert_agile/patches/issue_query_patch.rb` does. RedmineUP's plugins use
  `alias_method` pairs; if our module is prepended *before* their alias runs, their
  `alias_method :foo_without_x, :foo` captures **our** method as the original, our `super`
  reaches their `foo_with_x`, which calls `foo_without_x` — back into us. The first call then
  dies with `SystemStackError`. This is not theoretical: it happened on
  `IssueQuery#available_columns` during development.

  Methods aliased by the plugins installed alongside (`redmine_agile`, `redmine_contacts`,
  `redmine_contacts_helpdesk`) — verify with
  `grep -rn "alias_method :<name>," --include='*.rb' ../redmine_agile ../redmine_contacts*`
  before wrapping anything:

  | Method | Aliased by |
  | --- | --- |
  | `IssueQuery#available_columns` | redmine_agile, redmine_contacts_helpdesk |
  | `IssueQuery#issues` | redmine_agile, redmine_contacts_helpdesk |
  | `IssueQuery#initialize_available_filters` | redmine_agile |
  | `IssueQuery#joins_for_order_statement` | redmine_agile, redmine_contacts_helpdesk |
  | `IssuesController#parse_params_for_bulk_update` | redmine_agile |
  | `ProjectsHelper#project_settings_tabs` | redmine_agile, redmine_contacts, redmine_contacts_helpdesk |
  | `Issue#css_classes` | redmine_agile |
  | `Journal#css_classes` | redmine_contacts_helpdesk |

  `prepend` + `super` remains correct for methods nobody else touches, and adding **new** methods
  is always a plain `include`.
- **No global monkeypatching.** Colour support is a `RedmineExpertAgile::Colorable` concern
  included explicitly into the models that need it, never into `ActiveRecord::Base`; helpers are
  included where used, never into `ApplicationController`.
- **Never touch the database connection at load time.** Calling
  `ActiveRecord::Base.connection.tables` during class loading breaks `rake db:create` on a
  virgin database.
- **No inline `<script>`.** Views render markup only; Ruby→JS data crosses through a JSON island
  (`<script type="application/json" id="ea-...">`) read by a static asset. The board must work
  under `script-src 'self'`. An island is written as `json_escape(... .to_json).html_safe`, so a
  subject containing `</script>` cannot end it, whatever `escape_html_entities_in_json` says.
- **Colours follow the theme.** A background, text colour or neutral border reads core's Open Color
  variables with the old colour as fallback (`var(--oc-white, #fff)`, `--oc-gray-0..9`;
  open-color.css exists from Redmine 7.0, so 5.x/6.x get the fallback), and a pale state tint is
  its accent mixed into the surface (`color-mix(in srgb, #4fa35d 11%, var(--oc-white, #fff))`).
  Never a bare light literal for a surface or a dark one for text: dark themes redefine the
  variables, and a literal stays light under them (#103). Saturated accents may stay literal. The
  header of `expert_agile.css` lists the role of each step; the issue tree and epic picker
  stylesheets draw from `currentColor` instead.
- **Add the next migration number when changing schema; never edit a shipped migration.**
- **Plain `def ... end`** — Redmine 5.x still runs on Ruby 2.7, where endless method definitions
  are a syntax error.
- **Every settings key gets a declared default in `init.rb`.** Do not hide defaults in reader
  methods.
- **Comments explain our design on its own terms.** Do not describe, quote or judge how RedmineUP
  (or any other plugin) implements a feature; notes on running alongside it (aliased methods,
  name collisions, routes) are fine. Never copy its code — it is a reference for behaviour only.

## Development workflow (Docker)

Run everything from the **parent repo root** (`../../`).

```bash
# Start / rebuild the local stack (MariaDB + Redmine) — Redmine on :3000
docker-compose -f docker-compose.yml up --build
```

Migrations run automatically on container build via `REDMINE_PLUGINS_MIGRATE=1`. Code changes
take effect only after a rebuild, because the plugin is **`COPY`'d into the image** (see
`Dockerfile.dev`), not volume-mounted — a plain `restart` does not pick up edited source.

## Tests

MiniTest via Redmine's own harness; `test/test_helper.rb` loads Redmine's helper, so the suite
requires a Redmine environment.

```bash
# All plugin tests
bundle exec rake redmine:plugins:test NAME=redmine_expert_agile RAILS_ENV=test

# Single file / single test
bundle exec ruby -Itest plugins/redmine_expert_agile/test/unit/board_positions_test.rb
bundle exec ruby -Itest plugins/redmine_expert_agile/test/unit/board_positions_test.rb -n test_midpoint
```

From the parent repo root, via the compose test profile:

```bash
# Note the -e: the compose command reads PLUGIN from the *container's* environment, so a
# plain `PLUGIN=... docker-compose ...` prefix is ignored and the helpdesk suite runs instead.
docker-compose -f docker-compose.yml --profile test run --build --rm -e PLUGIN=redmine_expert_agile redmine-test
```

`test/test_helper.rb` provides `with_agile_settings(hash) { ... }` for scoping plugin settings.

## Git workflow

`main` is protected — release tags are cut only from merged `main`.

- Branch per unit of work, `type/short-desc` with Conventional-Commit types (`feat/`, `fix/`,
  `chore/`, `docs/`, `refactor/`, `test/`). Branch off latest `main`.
- Open a PR into `main`. CI (`ci.yml`, `docker-image.yml`) must pass. **Squash-merge.**
- Trivial docs/CHANGELOG-only tweaks may go straight to `main`. Anything touching Ruby/JS,
  migrations, i18n or behaviour needs a branch + PR.
- Never rewrite published history.
- **Credit outside contributors.** When a PR from outside the team adds a feature, a translation
  or a fix, its CHANGELOG entry credits them after the text with
  `Contributed by [@login](https://github.com/login).` (DE: `Beigetragen von …`), followed by
  links to the PR and, if there is one, its issue, so the release notes carry the credit. A merged
  outside PR without an entry gets one in the next release at the latest.

## Releases (tag-driven)

The version is the **single source of truth in `init.rb`** (`version '...'`): bump it and commit
first, then tag the same commit and push (`git tag vX.Y.Z && git push origin vX.Y.Z`).
`.github/workflows/release.yml` verifies that the `init.rb` version equals the tag (fails on
mismatch), builds `redmine_expert_agile-<version>.{zip,tar.gz}` from the tagged tree, and
publishes the release with notes taken from the matching `## [<version>]` CHANGELOG section.
A final step asks the plugin website (`expertZentrale/redmine-plugins`) to rebuild via a
`plugin-released` dispatch, using the `SITE_DISPATCH_TOKEN` secret (fine-grained token, Contents
read/write on that repo only); without it the site catches up on its weekly cron, and the step
never fails a release.

**Every release must also update `docs/redmine_org/`** — the copy-paste sources for the listing
at <https://www.redmine.org/plugins/redmine_expert_agile>. That directory renders **Textile**, not
Markdown (`h3.` headings, `*bold*`, `@code@`, `"label":url`), so these files are written in Textile
and are pasted in unedited. The directory keeps description and installation notes in **separate
fields** — keep them split. Part of the release commit, not an afterthought:

- `docs/redmine_org/releases/<version>.textile` — new file per release. User-facing changes only;
  the CHANGELOG is the source but this is not a copy of it. House shape:
  `h3. redmine_expert_agile <version> — <YYYY-MM-DD>`, then `h4. Added`/`Changed`/`Fixed`, always
  closing with `h4. Upgrade notes` (say "No migrations. Replace the plugin directory and restart."
  when that is all it takes).
- `docs/redmine_org/description.textile` — what the plugin *is*; update when a release adds a
  feature worth listing under *Features*, drops a limitation, or changes a design note, and bump
  the Redmine versions under *Requirements* when they move. **This one drifts silently**, because
  nothing forces it the way a release forces the notes: read it end to end against the CHANGELOG
  since the last tag before tagging, not just the part you happened to touch.
- `docs/redmine_org/installation.textile` — how to install and run it; update when a release
  changes a step (new migration, new permission or project module, new setting, new gem, or a
  change to how it coexists with RedmineUP Agile).

`docs/redmine_org/README.md` is the full checklist. `docs/` is excluded from the release archives,
so none of it ships to users.

## Architecture

### Bootstrap (`init.rb`)
Requires `lib/redmine_expert_agile.rb`, registers the plugin, its settings (board, colours,
estimates, sprints, charts), the `:expert_agile` and `:expert_agile_backlog` project modules
with their permissions, menus, and applies patches at the bottom.

`lib/redmine_expert_agile.rb` is the namespace plus typed settings readers — casting only, no
fallback values, because the defaults live in `init.rb`.

### Schema (`db/migrate/`)
- `expert_agile_data` — one row per issue: `position` (decimal), `story_points`, `sprint_id`.
  Unique index on `issue_id`.
- `expert_agile_sprints` — `name`, `description`, `status` (0 open / 1 active / 2 closed),
  `start_date`, `end_date`, `sharing` (Version-style: 0 none … 4 system).
- `expert_agile_colors` — polymorphic `container` + `color` (`#rrggbb`, validated and normalised
  by `ExpertAgileColor.normalize`), one composite index. `ExpertAgileColor::PALETTE` is only the
  picker's swatches and the source of every fallback colour, not a constraint on what is stored.
  A coloured element carries `--ea-accent`/`--ea-tint` inline and one CSS rule reads them — never
  add a CSS class per colour.

### Positions
`position` is a **decimal**, not a dense integer. The client reports
`{issue_id, target_status_id, prev_id, next_id}`; the server computes the midpoint and writes a
single row inside the same transaction as the issue save.
`RedmineExpertAgile::BoardPositions` rebalances a column when the neighbour gap gets too small.
This deliberately avoids re-indexing the whole column in the browser on every drop, which
corrupts ordering under concurrent drags and against cards paginated out of
view.

### Query layer
`ExpertAgileQuery < Query` (Redmine's `queries` table, STI). Board settings ride in the
serialized `options` column: `board_statuses`, `wip_limits` (`{status_id => [min, max]}`),
`color_base`, `swimlane_field`, `card_columns`, `board_type`, `totals`. `ExpertAgileChartsQuery`
stores `date_from`/`date_to` as explicit options — never recover a date range by parsing
generated SQL.
The sidebar's sprint links (`expert_agile_common/_sidebar`, every viewer of the board, the project's
`shared_expert_agile_sprints`) carry the board on screen with only `sprint_id` changed
(`expert_agile_board_state_params`) when on the board, and `sprint_id` alone from the planner or
charts: `retrieve_board_query` then switches the sprint on top of the restored session state, or as a
request-only override of the saved board the session points at, whose moves then send `stateParams`.
The running sprint's link keeps `active` while the board follows it.

### Charts (`lib/redmine_expert_agile/charts/`)
History is reconstructed by **one** query over `journal_details`, projected in a single pass into
a per-issue timeline, then walked once per date bucket — `O(journals)`, not
`O(dates × issues × journals)`. Results are cached in `Rails.cache` keyed on a scope fingerprint;
past dates are immutable. Chart.js is **vendored** under `assets/javascripts`, never taken from
another plugin's asset directory. The same goes for the Coloris colour picker
(`assets/javascripts/coloris.min.js` + `assets/stylesheets/coloris.min.css`, MIT, v0.25.0
unmodified — the CSS only gains the licence header its dist file lacks),
configured from a `data-ea-coloris` attribute by `expert_agile_colors.js`.

### Workflow enforcement
The board update calls `issue.new_statuses_allowed_to(User.current)` explicitly and returns a
specific error. WIP limits are **advisory** — they flag the column, they never block a move.
After the save it re-reads the status from the database and refuses the move if another
callback put the old one back — a 200 must mean the card stays where it was dropped.

The drop preview (`RedmineExpertAgile::MoveTargets`, rendered as `data-allowed-status-ids` on each
card) is built from the **same** calls the update enforces with — `editable?`,
`safe_attribute?('status_id')`, `new_statuses_allowed_to`. Plain cards share answers per
project/tracker/status/author/assignee, so a full board costs a handful of workflow queries; cards
with a parent, subtasks or a blocking relation are always asked through core one by one, because
their closable/reopenable state depends on other issues. Never reimplement the workflow rules
client-side or in a second code path: the preview must not be able to disagree with the refusal.
The server stays authoritative; the preview only shows its answer early.

### Swimlane drops
A drop into another lane writes the grouped field only for `ExpertAgileQuery::WRITABLE_SWIMLANES`
(assignee, category, target version, priority), through `safe_attributes=` after the status is set
and inside the move's transaction, then re-reads it against the requested lane like the status.
Every other lane is refused by name before anything is written. The board script sends
`swimlane_field` on every move and `swimlane_id` only when the card left its lane; the answer
carries `swimlaneId` and every lane's totals (`BoardGrid#swimlane_summaries`, the same numbers the
page renders). Never add a field to the allowlist that a drag should not set (project, tracker,
author, dates).

### Card context menu
Cards open Redmine's **own** issue context menu (core `context_menu.js`, included by the
`context_menu` helper): the board sits in `form#ea-board-form` with `data-cm-url` and a `back_url`
field, each card is `.hascontextmenu` with a hidden `ids[]` checkbox, and `link_to_context_menu`
gives keyboard and touch access. Core decides the entries, permissions and workflow — never build
a menu of our own or filter its entries. The board script only intercepts the menu's PATCH field
links (`/issues/:id` for one card, `/issues/bulk_update` for several) in the capture phase, sends
them with `fetch`, and redraws from the board page the redirect to `back_url` returns
(`swapBoard`: thead, tbody and the JSON island, keeping the table and its pinned head). A refusal
is the edit/bulk edit form; its `#errorExplanation` is shown as text. Every other entry stays
core's. Core leaves a right click on any link to the browser; a right click on the card's **own**
links (`.ea-card-id`, `.ea-card-subject`) is re-dispatched on the card so the subject opens the
menu, while links to other issues (epic, story, subtasks, field values) keep the browser's menu.

### Epics (`lib/redmine_expert_agile/epics.rb`)
An epic is an issue of a tracker listed in the `epic_tracker_ids` setting (empty = off); an issue
belongs to the **nearest epic ancestor** in Redmine's subtask tree. No table or custom field of its
own — never add one, so the parent filter, REST API, Gantt and story point roll-up keep seeing the
same data. `Epics.nearest(issues, user)` answers a whole list from the nested set (`root_id`,
`lft`, `rgt`) in one query and only considers epics the user may see; never walk `parent` per
card. Cards get the epic through `ExpertAgileQuery#card_epic` (batch-loaded per board, or per list
via `preload_card_epics` on the backlog). `hide_epics` (on by default) filters epic trackers out in
`board_filtered`, which every count and total goes through as well.
Epic swimlanes use `RedmineExpertAgile::EpicQueryColumn` (the one non-association lane); a drop
writes `parent_issue_id` (`WRITABLE_SWIMLANES['epic']`), re-read from `parent_id`, and
`Epics.lane_refusal` refuses a story's subtask and an epic by name before anything is written.
`Epics.progress(epics, user)` aggregates the visible non-epic descendants (count, closed, story
points) in one query; `ExpertAgileQuery#epic_progress` batches it over `epics_on_screen` (board epic
lanes, planner epic containers). The planner's `epic` container writes `parent_issue_id` and shows
only issues straight under an epic or under nothing.
The sprint and version tabs carry an epic panel (`_epic_panel`, `panel_epics`: open visible epics of the
project tree, not narrowed by the epic filter). Its entries are links that set the `expert_agile_epic_id`
filter (`expert_agile_epic_panel_params` rebuilds the whole planner state, saved id included), and drop
targets for `#update_epic`, which writes `parent_issue_id` with the epic tab's checks (`safe_attribute?`,
`Epics.lane_refusal`, target must be in `panel_epics`), re-reads `parent_id` and answers whether the card
still passes the filters (`shows_issue?`). `planner_layout` (`columns`|`list`) is a query option like
`container_type` — a plain switch link, kept in the session, a request-only tweak on a saved planner,
defaulting to the `planner_default_layout` setting; the list layout is CSS over the same card partial.
`sprint_descriptions` is a planner option too (off unless set, a session key, in the state params): sprint
lanes then carry the description as escaped plain text, `white-space: pre-line`, never as wiki markup.
Planner cards open core's context menu like board cards; `swapBacklog` redraws lanes, panel and island.
`RedmineExpertAgile::Hierarchy` answers `children`, `parents` and `descendant_rows` (epic overview,
`ExpertAgileEpicsController`) for a whole list in one visible-scoped query each; cards read them
through `ExpertAgileQuery#card_story` / `#card_subtasks`, batch-loaded by `load_for_board`.
The issue page's read-only sprint row (`Hooks#shown_sprint`) needs `sprints_on?` like the form's selector
and `IssueQueryPatch.sprints_offered?` like the list's sprint column, and names a sprint only through
`nameable_sprint`, else `SprintQueryColumn::HiddenSprint`'s neutral label.
Core's bulk edit form gets story points and the sprint from `view_issues_bulk_edit_details_bottom`; the
sprint list (`Hooks#bulk_edit_sprints`) is the intersection over the target projects (`@target_project`,
else the issues' own) under the form selector's conditions, and the chosen values come back from
`@issue_params` when core redraws the form. `IssuesControllerPatch.parse_agile_fields` treats each agile
field on its own (blank = untouched and dropped, `'none'` = cleared), so one never wipes the other.
The issue list's sprint filter (`expert_agile_sprint_id`, `active` resolved at query time) and
column (`SprintQueryColumn`) come from `IssueQueryPatch`, and so does the epic filter
(`expert_agile_epic_id`, while epics are on): everything below the chosen epics via the nested set,
like `Epics.progress`, with only epics the user may see counted, also for any/none; on the
planner's epic tab `=`/`!` also narrow the lanes (`ExpertAgileBacklogQuery#epic_lanes_filtered`). A QueryColumn grouped in SQL must
override `group_by_statement` — core groups by the column's name otherwise — and its
`group_value` must equal the SQL key, or the group counts come back empty. Group by a plain
column of a joined row (`ead_group.sprint_id`, joined through `joins_for_order_statement`),
never by a correlated subquery: MySQL's `ONLY_FULL_GROUP_BY` refuses the count, MariaDB does not.
The epic tree on core's issue list is `RedmineExpertAgile::IssueTree`: on a list sorted by parent task
first and not grouped (`applies?`), `view_issues_index_bottom` puts the page's epic rows (colour,
progress) and every other row's nearest epic into the `ea-issue-tree-data` island, three queries per
page whatever its size;
`expert_agile_issue_tree.js` only decorates core's rows (`idnt-N` depth, tree lines, folding), never
adds or moves one. `view_issues_sidebar_planning_bottom` links *Epics and stories* (`tree_list_params`)
in projects with an agile module and an epic tracker (`Epics.planned_in?`) — a link, not a saved query,
because a public query is either one project's or every project's.
The issue form's epic picker is `RedmineExpertAgile::EpicPicker` (`view_issues_form_details_bottom`, same
projects, `safe_attribute?('parent_issue_id')`, never on an epic): its island lists `Epics.open_scope`
narrowed by core's `valid_parent_project?`, and `expert_agile_epic_picker.js` only writes
`#issue_parent_issue_id` and fires its change event, so core's form update saves nothing and redraws the
picker from the server. Never save the epic through a path of our own. An issue under a non-epic parent only
shows its epic (`via`), as `Epics.lane_refusal` refuses such a card. The partial brings its assets
wherever epics are on, because core swaps the form without a page load when tracker or project change.
The epic page's *Add <tracker>* link (`Epics.new_issue_tracker`: first tracker of `Issue.allowed_target_trackers`
that is no epic and keeps `parent_issue_id`, only with `add_issues` + `manage_subtasks`) opens core's form.
Completing a sprint is `RedmineExpertAgile::SprintCompletion` (`ExpertAgileSprintsController#complete`):
open issues move like a planner move (journaled, `manage_expert_agile_backlog`, the issue's own
validation), then the sprint closes and the target may be activated — one transaction; a single
refusal rolls back everything and is reported per issue. Never relax `no_open_issues_when_closing`.
