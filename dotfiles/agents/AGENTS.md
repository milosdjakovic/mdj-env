# agents

The global rules every coding agent on this machine follows, whichever program runs it, in
`.config/agents/AGENTS.md`, stowed to `~/.config/agents/AGENTS.md` on every machine.

**One file, a pointer per agent.** Each agent reads its own global instructions file, so each one
gets a pointer to this file rather than a copy. Claude Code's is `~/.claude/CLAUDE.md`, linked from
the claude package, which imports this file. An agent added later gets the same, a link or a
one-line pointer from its own global file, made in the package that configures that agent. Never
write a rule into an agent's own file.

**A tool's rule lives with the tool.** This file holds rules for every machine and names a
tool's own rule file with the condition under which it applies, as the Rex section does for
`~/.config/rex/agent-rules.md`. A machine without that tool has no such file and the condition
never holds there. Write the rule into the tool's module and add a section here, never the rule
text here.

The `@path` line under a section is an import, expanded by an agent that supports one, Claude Code
among them, and read as a plain path by any other. `decisions/terminal-stack.md` has why.

## The project flow

`.config/agents/flow/` is the project flow, how work is recorded in any repository that takes it,
one with a `.flow.conf` at its root, set by Milos on 2026-12-11. `FLOW.md` holds its rules, every
agent's, `PROCEDURES.md` each case step by step, `bin/flow` the command, linked as `~/.local/bin/flow` from this package's `.local/bin`, and
`templates/` the files it writes. This is the kit: each repository that takes the flow keeps a copy
of it, `FLOW_VENDOR` in its `.flow.conf`, so anyone who clones the repository has the flow without
mdj-env. `flow sync` refreshes a copy and `flow check` refuses one that differs from the kit, so a
change goes into the kit and each repository syncs. `flow init` also writes a start hook running
`flow status` for each agent that has one, Claude Code, Codex and Gemini CLI, the last with
`--json` and a setting that makes it read `AGENTS.md`; every other agent is told by the
repository's `AGENTS.md`. Claude's `project-flow` skill, in the claude package, only points at
`FLOW.md` and `PROCEDURES.md`. The global `AGENTS.md` names `FLOW.md` with its condition, as it does Rex's rules. The
command is written for macOS's own bash 3.2, and `DEPENDENCIES` declares git and gh, gh optional
since the flow says so when GitHub cannot be reached. Olm.app's repository was the first to take it.
`decisions/project-flow.md` has why.
