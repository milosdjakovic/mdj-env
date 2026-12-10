# The project flow

Status. Every repository that takes it records its work by `~/.config/agents/flow/FLOW.md`, from the agents package, with the `flow` command and Claude's `project-flow` skill; Olm.app's repository was the first, on 2026-12-11.

## Now

A repository with a `.flow.conf` at its root uses the flow. State lives in files and transitions in
git: decision records with a `Status:` line, a folder per change with a proposal and tasks ending in
`## Stopped at`, archived with its `Outcome:`, changelog lines in `changelog.d/` gathered at release,
and the backlog as GitHub issues labelled inbox, next, later and maybe. Each change is an issue, a
branch and a worktree in `.worktrees/` at the repository's root, ignored but for its `.gitkeep`. A
commit that moves a state names it on `Refs:` or `Fixes:` lines. `flow status` runs at a Claude
session's start through a hook in the repository's `.claude/settings.json`, and `flow check` runs
among the repository's gates. The kit is `dotfiles/agents/.config/agents/flow/`, the command linked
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
