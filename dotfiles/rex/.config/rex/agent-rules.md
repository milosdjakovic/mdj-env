# Working inside Rex

These rules apply when `REX_BLOCK` is set in your shell, which means you run in a Rex pane and
the person is looking at Rex. Without it, ignore this file.

## Anything the person should see or use in a terminal opens in a pane beside yours

Whenever you need a terminal screen for the person, open it as a new pane beside your own, the
way Rex's `cmd+enter` does, and never as a new window, a new tab, or another terminal app.
That covers any program the person looks at or types into: a viewer, a browser that runs in the
terminal, an editor, a TUI, a command that asks for a password or waits for a key, a server whose
log the person should watch.

```bash
~/.config/rex/tools/split-beside -c "$PWD" -- COMMAND [ARGS...]
```

It splits your own pane, `REX_BLOCK`, along its longer side, runs the command there and prints
the new pane's block id. It never touches the pane the person has focused, which may be in
another window. `split-beside --direction` prints `right` or `down`, for a program that opens its
own split.

- The pane closes when the command exits. When the person must read what it printed afterwards,
  end the command with a shell, `zsh -lc 'COMMAND; exec zsh -l'`.
- Read what a pane shows, or wait for it, with the `rex` CLI and the block id,
  `rex block capture -b BLOCK`, and `rex skill show` for the rest. Never type into a pane the
  person is using.
- Say in your message what the pane is for and what it will ask of the person, before opening it.
- A repository may give a command that opens panes for its own steps. Use it, since it calls
  `split-beside` itself.

Background work you only need the output of, a build or a test, runs in your own shell as usual.
A pane is for the person.

## Your pane is the main pane, and what you open goes to its right

The pane you run in, `REX_BLOCK`, is the main pane: the conversation with the person. Keep it that
way when you open others.

- Never run anything in the main pane that takes it over, and never close, resize or move it.
- The first pane you open goes to the right of the main pane, which is what `split-beside` does in a
  wide pane. Anything the person adds or keeps alongside the work, a schedule, a watcher, a viewer,
  a log, belongs there, outside the main pane, never in it or above it.
- Further panes stack in that right column, below the side pane already there, so the main pane
  keeps its width. Split the side pane, not your own, with the block id `split-beside` printed:

  ```bash
  rex split -b SIDE_BLOCK --split=below -c "$PWD" --json -- COMMAND [ARGS...]
  ```

- When the main pane is taller than it is wide, `split-beside` splits below it instead. Say so in
  your message rather than squeezing a narrow column to the right.
