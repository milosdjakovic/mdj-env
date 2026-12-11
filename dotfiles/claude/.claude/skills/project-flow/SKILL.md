---
name: project-flow
description: Record and drive work in a repository that uses the project flow, one with a .flow.conf at its root, or set a repository up for it. Use for starting, resuming or finishing a feature or fix, capturing an idea or bug, sorting the inbox or backlog, writing, overriding or reverting a decision, cutting a release's changelog, and setting up the flow in a new repository. Not for repositories without .flow.conf unless the person asks to set it up.
---

# The project flow

The rules are `FLOW.md` in the repository's copy of the flow, the folder `FLOW_VENDOR` in
`.flow.conf` names, or `~/.config/agents/flow/FLOW.md` where there is no copy; read it once per
session before acting. The `flow` command does the mechanical parts, `<FLOW_VENDOR>/bin/flow` or
`flow` on PATH. The copy comes from the kit by `flow sync`: a change to the flow goes into the kit in
mdj-env, `dotfiles/agents/.config/agents/flow/`, then each repository syncs and commits its copy. This skill is the procedure for each case.
State lives in files, transitions in git: every step below ends in a commit that names what it
moved, `Refs: <decision id>`, `Refs: #N` or `Fixes: #N` on lines of their own before the
attribution, in the repository's title form, `FLOW_TITLE` in `.flow.conf`.

Never push, merge to a remote, publish a release or close someone else's issue without the person
saying so. `flow finish` merges locally and never pushes.

## Where things stand

Run `flow status`; a session start hook usually has, and its output is above. Tell the person in a
few lines: what is in progress and its `Next:`, open questions waiting on them, the inbox count,
what is waiting for a release. When the inbox holds anything, offer to sort it.

## Capture an idea or bug

`flow note "short title"`. One line, no triage now. If it lands offline, say so; the next
`flow status` shows it until it is filed with `gh issue create`.

## Sort the inbox

For each inbox issue, ask the person which bucket, `next`, `later` or `maybe`, or declined. Then
`gh issue edit N --remove-label inbox --add-label <bucket>`; declined is
`gh issue close N --reason "not planned" --comment "<why>"`. Ask in one numbered list, not one by one.

## Start a change

1. From the main checkout: `flow start N` for an existing issue, `flow start "title"` for a new one.
2. Work only in the worktree it prints, `.worktrees/<N>-<slug>`. Change into it for every command.
3. Fill in `proposal.md` first, Problem, What changes, Out of scope, Done when, and `Spec:` naming
   each living spec it will change, comma separated, or `none`. Turn the work into ticked-off tasks
   in `tasks.md`. Commit.
4. When the person asked to plan first, stop here and show the proposal.

## Work and stop

- Commit as you go, in the worktree.
- Change the living spec in the same commit as the behaviour it describes.
- Write the changelog line in `changelog.d/<N>-<slug>.md`: `Added:`, `Changed:`, `Fixed:` or
  `Removed:` and a sentence a person would understand.
- Anything that installs into shared places, an app in `/Applications`, a daemon, keys, comes from
  the main checkout only. Build and test the worktree into its own folders.
- **Before the session ends or the context is about to run out,** rewrite `## Stopped at` in
  `tasks.md`: `Last done:` the last finished step, `Next:` the exact next step, `Open questions:`
  what waits on the person or `none`. Commit. This is what makes the work resumable.

## Resume

From `flow status`, change into the worktree, read `tasks.md` from `## Stopped at`, then the
proposal. Continue from `Next:`. Read nothing else first unless `Next:` points at it.

## Finish

1. In the worktree, tick the tasks, set `Outcome: Done`, check the spec and changelog line exist.
2. `flow finish`. It refuses with a list of what is missing; fix each and run it again. It runs the
   repository's gate, archives the change, merges into the main branch, closes the issue, and
   removes the worktree and branch.
3. Say it is merged and not pushed, and ask before pushing.

## Abandon

Set `Outcome: Abandoned, <why>` in the proposal, commit, `flow finish`. The issue closes as not
planned with the reason; the proposal stays readable in `changes/archive`.

## A decision

1. `flow decide "title"` prints the new file. Fill in Context, Decision, Consequences, and Rejected
   with every option turned down and why. `Status: Proposed` until the person agrees, then
   `Accepted`.
2. Link it from the living spec it shapes, and name it in the commit, `Refs: <file name>`.

## Override a decision

Write the new decision as above, its Context naming the old one. Set the old one's status to
`Superseded by <new file name without .md>`. Change nothing else in the old one. One commit names
both.

## Revert

1. `git revert <commit>` on the main branch, or in a worktree when it needs more than the revert.
2. Each decision the reverted commit made: `Status: Reverted <YYYY-MM-DD> by <revert commit short
   hash>`.
3. A `changelog.d` line, `Removed:` or `Changed:`, saying what went back.
4. Reopen the issue when there was one, `gh issue reopen N --comment "<why>"`.
5. `flow check` confirms the named commit exists.

## Release

1. The repository's versioning rule picks the number from `changelog.d`: in 0.x, any Added,
   Changed or Removed line moves the minor, Fixed alone moves the patch.
2. Set the version where the repository keeps it, then `flow release X.Y.Z`, then the gates.
3. Follow the repository's own release steps for the commit, tag and publishing, asking before
   anything leaves the machine.

## Set up a repository

1. `flow init` in the main checkout. It writes `.flow.conf`, the repository's copy of the flow in
   `tools/flow`, the folders, `.worktrees/` with its ignore lines, the GitHub labels and a session
   start hook in `.claude/settings.json` that runs the copy.
2. Set `.flow.conf`: the docs folder, the living specs, the gate command, the commit title form,
   the main branch, the prefix of the flow's own commits and the copy's folder.
3. Add to the repository's `AGENTS.md` that it uses the project flow, pointing at the copy's
   `FLOW.md`, and run `<FLOW_VENDOR>/bin/flow check` among its gates, so the gate needs nothing
   outside the repository.
4. Find every tool of the repository's own that walks the file tree and make it skip `.worktrees`.
5. Record the adoption as the first decision.
