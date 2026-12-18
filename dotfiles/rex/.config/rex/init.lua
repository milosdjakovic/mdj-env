-- Rex reads this file at server start and on `rex config reload`, never on its own, so a change
-- here shows only after that reload. dotfiles/rex/AGENTS.md has the rest.

local terminal = "com.superlogical.terminal"
local config_home = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local tools = config_home .. "/rex/tools/"

-- Where the pane the key was pressed in sits. The foreground process is the shell at its prompt
-- or whatever runs in front of it, and its directory is a plain path, where the reported pwd can
-- be a file URL. Home is the answer when neither can be read.
local function pane_cwd(block_id)
  local p = rex.block.call(terminal, "process", { block_id = block_id })
  if p ~= nil then
    if p.foreground ~= nil and p.foreground.cwd ~= nil then return p.foreground.cwd end
    if p.child ~= nil and p.child.cwd ~= nil then return p.child.cwd end
  end
  return os.getenv("HOME")
end

-- Whether the pane the key was pressed in fills its window. Rex keeps a zoom only while the
-- zoomed pane has focus, so opening the float clears it, and tools/return-to-caller gives it back when
-- the tool exits.
local function pane_zoomed(session_id, block_id)
  if session_id == nil or block_id == nil then return false end
  local view = rex.session.view{ session_id = session_id }
  if view == nil then return false end
  for _, w in ipairs(view.windows or {}) do
    if w.zoomed_block_id == block_id then return true end
  end
  return false
end

-- One floating pane over the current tab, running one tool in the calling pane's directory. A
-- tool is the script name and nothing else, so adding one is a script in tools/ and a binding
-- below. The pane closes when the tool exits, and the layer goes with it since the pane is its
-- only block. MDJ_REX_TARGET names the pane the key was pressed in, because inside the float
-- REX_BLOCK names the float itself. Every tool runs inside tools/return-to-caller, which focuses
-- that pane again as the tool exits, and MDJ_REX_ZOOMED tells it the calling pane was zoomed.
rex.action{
  name  = "float_tool",
  title = "Open a Tool in a Floating Pane",
  args  = { tool = "string", title = "string", width = "number?", height = "number?" },
  run   = function(ctx, args)
    local w, h = args.width or 0.9, args.height or 0.9
    local _, err = rex.session.new_layer{
      bounds = { (1 - w) / 2, (1 - h) / 2, w, h },
      focus  = true,
      layout = {
        block = {
          flavor  = terminal .. ".shell",
          label   = args.title,
          options = {
            cwd     = pane_cwd(ctx.block_id),
            command = {
              "env",
              "MDJ_REX_TARGET=" .. (ctx.block_id or ""),
              "MDJ_REX_ZOOMED=" .. (pane_zoomed(ctx.session_id, ctx.block_id) and "1" or ""),
              tools .. "return-to-caller", tools .. "upper-slots", tools .. args.tool,
            },
          },
        },
      },
    }
    if err ~= nil then error(err, 0) end
  end,
}

-- Back to the pane focus was on before, in any tab or session. The server makes where it lands
-- the newest, so calling it again returns, which is what makes it a toggle rather than a walk.
rex.action{
  name  = "last_pane",
  title = "Go to the Last Pane",
  run   = function()
    local _, err = rex.call("focus_history.reverse", {})
    if err ~= nil then error(err, 0) end
  end,
}

-- These keys are the reference. The Herdr app, a backup, carries the same set in
-- dotfiles/herdr-app/.config/herdr-app/keys.json, so the fingers do not change between the two, and
-- a key changes here first and there only where the herdr-app piece is used. A binding here stacks over the key the app ships with, so taking a key Rex
-- uses, cmd+shift+g from Go to Directory or cmd+alt+h from Hide Others, needs nothing more.
-- Herdr's spaces are Rex's sessions. Keys Rex already ships with the shared meaning, new tab,
-- new session on cmd+shift+n, close window on cmd+shift+w, the splits on cmd+d, cmd+shift+d and
-- cmd+enter, and zoom on cmd+shift+enter, are not repeated here.
--
-- One key per action. cmd+shift acts on panes, hjkl moving between them in space, and the
-- brackets step through a list, cmd+shift for tabs and cmd+alt for sessions.

-- The three tools, as VS Code places source control, the explorer and search.
rex.bind("cmd+shift+g", "float_tool", { tool = "lazygit.sh", title = "git" })
rex.bind("cmd+shift+e", "float_tool", { tool = "browse.sh", title = "files" })
rex.bind("cmd+shift+f", "float_tool", { tool = "find.sh", title = "fuzzy search", width = 0.8, height = 0.8 })

-- Tabs.
rex.bind("cmd+shift+[", "client.tab.previous")
rex.bind("cmd+shift+]", "client.tab.next")
rex.bind("f2", "client.tab.rename")
for i = 1, 9 do
  rex.bind("cmd+" .. i, "client.tab.goto", { index = i })
end

-- Spaces, which Rex calls sessions.
rex.bind("cmd+alt+]", "session.next")
rex.bind("cmd+alt+[", "session.previous")
rex.bind("cmd+ctrl+w", "session.close")
rex.bind("shift+f2", "session.rename")
-- One window with Sessions, Blocks and Activity sections, each key opening it on its own section.
-- Activity takes cmd+k from Rex's Change Session, since it is the one used most, and sessions
-- move to cmd+s. cmd+. is Rex's own Show Activity, the sidebar view, and is left alone. Herdr
-- binds neither k nor s.
rex.bind("cmd+k", "pane.view_activity")
rex.bind("cmd+s", "session.switch")
rex.bind("cmd+p", "pane.go_to")

-- Panes and the sidebar.
rex.bind("cmd+shift+h", "pane.focus.left")
rex.bind("cmd+shift+j", "pane.focus.down")
rex.bind("cmd+shift+k", "pane.focus.up")
rex.bind("cmd+shift+l", "pane.focus.right")
-- The last two panes, and a walk through the rest. Rex's server keeps one focus history across
-- panes, tabs and sessions. last_pane asks it with no cursor, so each call starts from where focus
-- is now and two in a row come back, a toggle. Navigate Back and Forward are the app's walk, which
-- keeps its place while repeated, as vim's jumplist does on ctrl+o and ctrl+i.
rex.bind("cmd+shift+;", "last_pane")
rex.bind("cmd+shift+o", "client.navigate.back")
rex.bind("cmd+shift+i", "client.navigate.forward")
-- Zoom keeps Rex's own cmd+shift+enter and also takes z, tmux's zoom key, so it sits on the left
-- hand beside the other pane keys. The one exception to one key per action, asked by Milos.
rex.bind("cmd+shift+z", "pane.zoom")
rex.bind("cmd+b", "client.sidebar.toggle")
rex.bind("cmd+/", "client.sidebar.toggle")
-- The Herdr app uses cmd+shift+b for its sidebar too, so the chord works in both, asked by Milos.
rex.bind("cmd+shift+b", "client.sidebar.toggle")

-- Keys Rex ships that this set leaves out, taken away so each action has one key and Rex matches
-- Herdr. The second keys for tabs, the arrow copies of the pane keys, moving a tab or a pane, the
-- extra split directions, and Float Pane on cmd+alt+enter. Rex warns about an unbind of a key it
-- does not bind, so only keys Rex ships belong here.
for _, key in ipairs({
  "ctrl+tab", "ctrl+shift+tab",
  "ctrl+shift+up", "ctrl+shift+down", "cmd+alt+enter",
  "cmd+shift+left", "cmd+shift+up",
  "cmd+alt+left", "cmd+alt+right", "cmd+alt+up", "cmd+alt+down",
  "cmd+alt+shift+left", "cmd+alt+shift+right", "cmd+alt+shift+up", "cmd+alt+shift+down",
}) do
  rex.unbind(key)
end
