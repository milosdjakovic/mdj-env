# Rules for every coding agent on this machine

These apply to any agent, in any project, whichever program runs it. Each agent's own global
instructions file points here rather than holding rules of its own, so a rule is written once.
Linked from mdj-env, `dotfiles/agents/.config/agents/AGENTS.md`, so change it there.

A rule that belongs to one tool lives with that tool and is named below with the condition under
which it applies. Read and follow the file when the condition holds. An agent that expands
`@path` imports gets the file itself, others read it.

## Inside Rex

When `REX_BLOCK` is set in your shell, you run in a Rex pane, and the rules in
`~/.config/rex/agent-rules.md` apply: anything the person should see or use in a terminal opens
in a pane beside your own, never in a window or a tab.

@~/.config/rex/agent-rules.md

## In a repository with a `.flow.conf`

A repository with a `.flow.conf` at its root uses the project flow: its work, decisions, backlog,
worktrees and releases are recorded as `~/.config/agents/flow/FLOW.md` says, and `flow status` is the
first thing to run.

@~/.config/agents/flow/FLOW.md
