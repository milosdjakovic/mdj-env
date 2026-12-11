---
name: project-flow
description: Record and drive work in a repository that uses the project flow, one with a .flow.conf at its root, or set a repository up for it. Use for starting, resuming or finishing a feature or fix, capturing an idea or bug, sorting the inbox or backlog, writing, overriding or reverting a decision, cutting a release's changelog, and setting up the flow in a new repository. Not for repositories without .flow.conf unless the person asks to set it up.
---

# The project flow

The rules and procedures travel with the flow itself, so every agent has the same ones. Read both
before acting, once per session:

- `FLOW.md`, the rules, and `PROCEDURES.md`, each case step by step;
- from the repository's copy, the folder `FLOW_VENDOR` in `.flow.conf` names, `tools/flow` by
  default, or from the kit, `~/.config/agents/flow/`, in a repository without a copy, or to set one
  up.

Then follow the procedure for the case at hand. A change to the flow goes into the kit in mdj-env,
`dotfiles/agents/.config/agents/flow/`, then each repository runs `flow sync` and commits its copy.
