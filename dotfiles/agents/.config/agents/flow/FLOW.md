# The project flow

How work is recorded in a repository that uses this flow, one with a `.flow.conf` at its root. Every
agent follows it, whichever program runs it. The `flow` command does the mechanical parts, and
`PROCEDURES.md` beside this file walks each case step by step. Set by Milos on 2026-12-11.

## The repository's copy

A repository keeps its own copy of the flow, this file, the command and its templates, in the folder
`FLOW_VENDOR` in `.flow.conf` names, so anyone who clones it has all of it and needs only git and gh.
Run the command from there, `<FLOW_VENDOR>/bin/flow`, or as `flow` where mdj-env's agents package
links it. The copy comes from the kit, `~/.config/agents/flow/` in mdj-env, through `flow sync`, and
`flow check` refuses a copy that differs from the kit wherever the kit is on the machine. Change the
kit, never the copy, then sync.

## Where state lives

State is in files, transitions are in git. A file says where a thing stands now; the commit that
changed it says who, when and why. Nothing reads state out of commit messages.

| What | Where |
|---|---|
| What is true now | the repository's living specs, `FLOW_SPECS` in `.flow.conf`, changed in the same commit as the code |
| A decision | `FLOW_DOCS/decisions/YYYY-MM-DD-HHMM-slug.md`, its `Status:` line |
| A feature or fix in progress | `FLOW_DOCS/changes/<issue>-<slug>/`, `proposal.md` and `tasks.md`, worked in `.worktrees/<issue>-<slug>` |
| A finished or abandoned change | `FLOW_DOCS/changes/archive/<issue>-<slug>/`, its `Outcome:` line |
| A line for the next release | `changelog.d/<name>.md`, gathered into `CHANGELOG.md` by `flow release` |
| Bugs, ideas, the backlog | GitHub issues, labelled `inbox`, `next`, `later` or `maybe` |
| A release | its tag, `vMAJOR.MINOR.PATCH` |

## Starting a session

Run `flow status` first, whichever agent you are. A start hook does it by itself where the
agent has one, Claude Code's `.claude/settings.json`, Codex's `.codex/hooks.json` and Gemini CLI's
`.gemini/settings.json`, and the repository's `AGENTS.md` says so for every other. Each hook runs
`flow status --json`: the person sees a short summary in a column grid, `flow status --brief`, with the release, the
branch, what is in progress and its next step, the backlog's counts, what waits for a release and
what to say first, and the agent gets the full status. It says the last release,
the branch and anything uncommitted, every worktree with its change's `Next:`, decisions still
`Proposed`, the changelog lines waiting for a release, and the backlog. Offer to sort the inbox when
it holds anything. To resume a change, go into its worktree and read its `tasks.md`, the
`## Stopped at` section first.

## A change

1. **Start.** `flow start ISSUE` or `flow start "title"`, which opens the issue, makes the branch
   `<issue>-<slug>` and its worktree `.worktrees/<issue>-<slug>`, and writes the proposal and tasks
   from their templates. Fill in the proposal before the code: the problem, what changes, what is
   out of scope, how it is known to be done, and `Spec:` naming each living spec it will change, or
   `Spec: none`.
2. **Work in the worktree,** never in the main checkout. Commit as you go. A build that installs
   anything shared, an app into `/Applications`, a daemon, a key, comes from the main checkout only;
   a worktree builds and tests into its own folders.
3. **Stop well.** Before a session ends, or when its context is about to run out, update
   `## Stopped at` in `tasks.md`: `Last done:`, `Next:`, `Open questions:`, then commit. The next
   session continues from `Next:` without reading anything else first.
4. **Finish.** `flow finish` from the worktree checks that every task is ticked, `Outcome:` is set,
   each `Spec:` file changed on the branch, a `changelog.d` line exists, and the gate passes; then it
   archives the change, merges the branch into the main branch, closes the issue, and removes the
   worktree and the branch. It never pushes. An abandoned change sets `Outcome: Abandoned, <why>`
   and needs no spec or changelog line.

## A decision

A decision worth keeping is a file in `decisions/`: `Status:`, `Date:`, then Context, Decision,
Consequences and Rejected, the options turned down and why. `flow decide "title"` writes one from
the template. Link it from the living spec it shapes. Name it in the commit that makes it,
`Refs: <file name without .md>`.

- **Statuses:** `Proposed`, `Accepted`, `Superseded by <id>`, `Reverted <date> by <commit>`.
- **Override:** a new decision; the old one becomes `Superseded by <new id>` and stays.
- **Revert:** `git revert` the commit; the decision becomes `Reverted <date> by <revert commit>`;
  a `changelog.d` line says what went back; the issue is reopened when there was one.
- Nothing is deleted. A rejected or reverted idea stays readable where it was.

## Commits

The repository's title form, `FLOW_TITLE` in `.flow.conf`. A commit that moves a state names it on
lines of its own at the end of the message, before any attribution: `Refs: <decision id>`,
`Refs: #<issue>`, `Fixes: #<issue>`. `git log --grep '<id>'` is then that thing's whole history.

## The backlog

- **inbox:** anything captured and not yet sorted. `flow note "text"` files one in a second. When
  GitHub cannot be reached it lands in `FLOW_DOCS/inbox-offline.md` and says so, and `flow status`
  shows it until it is filed.
- **next:** coming soon. **later:** decided, not soon. **maybe:** kept so it is not lost.
- Declined is closed as not planned with the reason in a comment, never deleted.

## Releases

The repository's versioning rule decides the number. `flow release X.Y.Z` gathers `changelog.d`
into `CHANGELOG.md` under `## X.Y.Z, DATE`, grouped as Added, Changed, Fixed, Removed, and removes
the fragments. The tag and the published release follow the repository's own release steps.

## Checks

`flow check` refuses: a decision without a known status, or whose `Superseded by` or `Reverted ...
by` names something missing; an open change without `proposal.md`, `tasks.md` or its `## Stopped
at`; an archived change without `Outcome:`; a `changelog.d` line that does not start with Added,
Changed, Fixed or Removed. A repository runs it among its gates.

## Worktrees

`.worktrees/` at the repository's root, its `.gitkeep` tracked and everything else ignored. A tool of
the repository's own that walks the tree skips `.worktrees`.
