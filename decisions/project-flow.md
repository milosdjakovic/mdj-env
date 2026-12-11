# The project flow

Status. Every repository that takes it records its work by `~/.config/agents/flow/FLOW.md`, from the agents package, with the `flow` command and Claude's `project-flow` skill; Olm.app's repository was the first, on 2026-12-11.

## Now

A repository with a `.flow.conf` at its root uses the flow. State lives in files and transitions in
git: decision records with a `Status:` line, a folder per change with a proposal and tasks ending in
`## Stopped at`, archived with its `Outcome:`, changelog lines in `changelog.d/` gathered at release,
and the backlog as GitHub issues labelled inbox, next, later and maybe. A small fix is one commit on the
main branch; a feature or larger fix is an issue and a branch, checked out in place in the main
checkout by default; a worktree in `.worktrees/` at the repository's root, ignored but for its
`.gitkeep`, is opened only when the person asks or a second change runs beside one under way. A
commit that moves a state names it on `Refs:` or `Fixes:` lines. `flow status` runs at a Claude
session's start through a hook in the repository's `.claude/settings.json`, and `flow check` runs
among the repository's gates. Each repository keeps a copy of the kit in its own tree, `tools/flow`
by default, so anyone who clones it has the flow; `flow sync` refreshes the copy from the kit and
`flow check` refuses a copy that differs wherever the kit is on the machine. Every agent finds the
rules on its own: `AGENTS.md` opens with running `flow status` and reading `FLOW.md` and
`PROCEDURES.md`, and `flow init` writes a start hook for each agent that has one, Claude Code's
`.claude/settings.json`, Codex's `.codex/hooks.json`, and Gemini CLI's `.gemini/settings.json`, which
takes `flow status --json` and is set to read `AGENTS.md`. The kit is `dotfiles/agents/.config/agents/flow/`, the command linked
as `~/.local/bin/flow`, and the global agents rules name `FLOW.md` with the `.flow.conf` condition.

## Rejected

- **GitHub's Spec Kit**, 2026-12-11. Built to generate new features from a constitution through
  spec, plan and tasks documents, heavy for an app that already exists, and silent on a decision
  being overridden or reverted.
- **OpenSpec as it ships**, 2026-12-11. Closest in spirit, and its change folders are kept, but it
  would restructure Olm's forty living design documents, and it brings a Node tool and commands of
  its own.
- **State read out of git**, commit trailers or tags as the state, 2026-12-11. Knowing where things
  stand would need the history replayed, and a rebase or squash rewrites it. Git keeps the
  transitions, files keep the state.
- **Worktrees beside the checkout**, `../.worktrees/<feature>` as mdj-env has them, 2026-12-11. Milos
  chose them inside the repository, ignored, so everything of a project sits under it; the
  repository's own tree walkers skip `.worktrees` instead. mdj-env's own rule is unchanged.
- **Numbered records**, 0001 and on, 2026-12-11. Two parallel worktrees would take the same number.
  Changes are named by their issue number and decisions by their date and time.
- **One shared changelog section edited by every change**, 2026-12-11. Two branches would conflict on
  the same lines at merge, so each change writes its own file in `changelog.d/`.

- **The flow only in mdj-env**, every repository pointing at `~/.config/agents/flow`, 2026-12-11.
  Anyone who cloned Olm without mdj-env had no command, a start hook that failed and rules at a path
  that did not exist. Each repository now carries a copy.
- **A repository of its own for the kit**, installed per machine, 2026-12-11. Cleaner for many
  repositories, but one more thing to install and keep current, and a clone still would not work
  alone.

- **A start hook as the only way in**, 2026-12-11. OpenCode, Cursor and Copilot have none that
  runs a command at session start in a form this could rely on, and a hook in Codex or Gemini runs
  only once the person trusts it. `AGENTS.md` telling every agent to run `flow status` works for
  all, and the hooks only save the step where they exist.
- **The procedures only in Claude's skill**, 2026-12-11. Other agents got the rules without the
  steps. They are `PROCEDURES.md` in the kit and every copy, and the skill points at them.

- **A worktree for every change**, 2026-12-11, the first rule. A repository whose trials need its
  installed app, as Olm's do, builds the install from the main checkout, so work in a worktree had
  to be merged before it could be tried. Worktrees are kept for parallel work and when asked.

## Log

**2026-12-11 00:50.** Built at Milos's request after Olm's 0.2.0 release, which set semantic
versioning as Olm's rule. Asked for a way to record work, bugs and decisions, overrides and reverts,
something a new session reads to know where things stand and resume, a backlog that keeps later
and maybe ideas, a skill so other projects can take it, and one worktree per feature in a
`.worktrees` folder inside the repository. The kit, the command and the skill were written here,
and Olm adopted it with its first three decision records. Tried end to end in a throwaway
repository: status, a refused early finish, finish with its gate, archive, merge and cleanup,
release and decide. Found there that macOS's awk takes no newline in a `-v` value, so `flow release`
reads the new section from a file. `gh` was installed on this machine but declared nowhere; it is
now in the Brewfile, the map and the agents package's `DEPENDENCIES`.

**2026-12-11 09:15.** Asked by Milos whether anyone working on Olm has the flow; they did not, since
only the settings and records were in Olm. Each repository now keeps a copy of the kit,
`FLOW_VENDOR` in `.flow.conf`, written by `flow init` and refreshed by `flow sync`, with its start
hook and gate running the copy, and `flow check` refusing drift from the kit. Tried with an empty
home folder and no gh: the copy's check, status and decide all ran.

**2026-12-11 09:20.** Asked by Milos whether Codex, Gemini, OpenCode and the rest get the rules when
started in Olm. They read `AGENTS.md`, except Gemini CLI, which reads `GEMINI.md` unless
`context.fileName` says otherwise. Codex and Gemini both have project start hooks, from their
documentation at developers.openai.com/codex/hooks and geminicli.com/docs/hooks: Codex takes plain
text and gives no project folder, so its hook finds the root through git; Gemini takes only JSON,
`hookSpecificOutput.additionalContext`, so `flow status --json` was added. None of those agents is
installed here, so each hook command was run as its agent would run it, and each file checked as
JSON, not run inside the agent. The procedures moved from the skill into `PROCEDURES.md`.

**2026-12-11 10:50.** Milos opened a Claude session in Olm and saw nothing of the flow, since a start
hook's output goes to the model only. Every hook now runs `flow status --json`, the box of
`flow status --brief` as `systemMessage`, which Claude Code, Codex and Gemini CLI show the person,
and the full status as `additionalContext`. The issues are fetched once per run, and `gh auth status`
was dropped as a check before each call, since each call reports its own failure, taking the hook
from 1.9 s to 1.2 s.

**2026-12-11 11:05.** The first box showed badly in Claude Code: its own label, `SessionStart:startup says:`,
runs into the first line, and its frame doubled with the box's lines. The summary is now plain text in
a column grid, the backlog's counts aligned one above another, no rules or dots, opening with a blank
line so the label sits alone, and every line under 45 characters. Shaped with Milos before it was built.

**2026-12-11 11:30.** Milos proposed worktrees only when asked or when work runs in parallel. Agreed,
with the reason above, and the ceremony now fits the size: a small fix one commit on the main
branch, a feature or larger fix its own branch in place, `flow start --worktree` for the rest.
`flow finish` works from either, and `flow status` finds a change checked out, in a worktree, or
paused on its branch. Tried in a throwaway repository with a stand-in gh: start in place, a second
start in place refused, a pause, a worktree beside it, finish in place, finish the worktree.
