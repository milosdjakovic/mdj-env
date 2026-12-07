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
