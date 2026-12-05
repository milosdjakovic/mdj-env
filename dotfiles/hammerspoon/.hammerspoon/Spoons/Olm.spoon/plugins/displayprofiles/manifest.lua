-- DisplayProfiles, what it declares about itself.
--
-- The one external tool is the arrangement engine itself, displayplacer, resolved
-- once and handed to engine.lua, which never probes for it on its own. Without it
-- the spoon still starts, it simply manages nothing and says why.
return {
  -- The contract this manifest was written against, see apiVersion in docs/PLUGIN-CONTRACT.md.
  apiVersion = 1,

  about = {
    title = "Display Profiles",
    description = "Keep saved display arrangements applied whenever the same monitors are attached.",
    author = "Milos Djakovic",
    version = "0.1",
    license = "MIT",
  },

  -- The directory is displayprofiles, one word, while the identity everywhere
  -- outside this folder, plugins.toml, the registry, the launcher row, is
  -- displayProfiles.
  name = "displayProfiles",

  -- The row icons, named by the rows and drawn by Olm.
  icons = {
    apply = { emoji = "✅", sf = "checkmark.circle" },
    profile = { emoji = "🖥️", sf = "rectangle.on.rectangle" },
    displays = { emoji = "📺", sf = "rectangle" },
    reapply = { emoji = "🔄", sf = "arrow.triangle.2.circlepath" },
    rename = { emoji = "✏️", sf = "pencil" },
    delete = { emoji = "🗑️", sf = "trash" },
    capture = { emoji = "➕", sf = "plus" },
    save = { emoji = "💾", sf = "square.and.arrow.down" },
    no = { emoji = "↩️", sf = "arrow.uturn.backward" },
    back = { emoji = "⬅️", sf = "chevron.left" },
    hint = { emoji = "⌨️", sf = "keyboard" },
    warn = { emoji = "⚠️", sf = "exclamationmark.triangle" },
  },

  needs = {
    tools = {
      { name = "displayplacer", kind = "path", policy = "optional", unit = "engine",
        reason = "reading and applying display arrangements",
        origin = { brew = "displayplacer" } },
    },
    -- Everything below is a fact about this machine or this person's own monitors,
    -- and none of it can be shipped as a working default on a fresh install.
    data = {
      -- Keyed by host, the whole profiles table out of displays.toml rather than one
      -- machine's slice of it. This plugin takes its own slice, using the host below, so a
      -- person's own file stays one plain table and nothing in between has to know its shape.
      profiles = { source = "user", policy = "optional",
        breaks = "no curated arrangement exists for this host, so the tool manages "
          .. "nothing here until one is added to this machine's hammerspoon-displays.toml or captured "
          .. "from the chooser" },
      host = { source = "root", policy = "optional",
        breaks = "no curated arrangement can be found, since they are keyed by host, and the "
          .. "captured store has no key to save under either, so it is disabled and the "
          .. "chooser is empty" },
      storePath = { source = "root", policy = "optional",
        breaks = "the captured profile store has no file to read or write, so it "
          .. "is disabled and the chooser shows only the curated profiles" },
      -- Whether Olm.app serves this tool right now, so this engine stands aside while the app
      -- applies, one applier at a time, docs/DESIGN-APP-DISPLAY-PROFILES.md, step 7.1d.
      appServes = { source = "root", policy = "optional",
        breaks = "Hammerspoon goes on applying while Olm.app serves display profiles, so every dock "
          .. "applies the arrangement twice and each side reads the other's apply as a new change" },
      settleDelay = { source = "user", policy = "optional",
        breaks = "a burst of screen events is coalesced with the built in one and a "
          .. "half second window rather than one tuned for this setup" },

      -- Three root computed words, the trickle migration onto the shared stage. stagePresent
      -- is the hotkey door, reached through this plugin's own M.show, and through the
      -- registered special row dispatch, this tool proposing no key of its own. redrawPresented
      -- is the async status seam, the engine's own screen watcher asking to be redrawn once
      -- the active profile changes while this presentation, and no other, is what the stage
      -- is actually showing. stagePop, contract v3's own addition, docs/BRIEF-CONTRACT-V3.md,
      -- is what every child level's own Back row, and every successful rename, delete, and
      -- capture, leaves a level through, the one thing a child pushed from select cannot
      -- express on its own. All three optional, all three degrading to an inert press or a
      -- silently skipped redraw, never a crash, since a plugin asking before the stage's own
      -- configure has run is a wiring defect rather than a state a key press should silently
      -- swallow.
      stagePresent = { source = "root", policy = "optional",
        breaks = "this plugin's own launcher row opens nothing, since M.show has no other way to reach the shared stage" },
      redrawPresented = { source = "root", policy = "optional",
        breaks = "the active marker stays stale after a screen change lands while the tool is open, since M.refresh has no other way to reach whatever is on screen" },
      stagePush = { source = "root", policy = "optional",
        breaks = "Displays and Rename in the actions pane open nothing, since a verb has no other way to open a level" },
      stageSelectedItem = { source = "root", policy = "optional",
        breaks = "every verb of the actions pane finds no profile to act on and does nothing" },
      stagePop = { source = "root", policy = "optional",
        breaks = "every child level's own Back row, and a successful rename, delete, or capture, all stand on the level they meant to leave rather than returning to its parent" },
    },
  },

  -- No provides. This tool has no alias, in its defaults or in keymap.toml, so it is reached only by
  -- opening the picker itself, never by a typed scope.

  -- Opened from the launcher only, so it proposes no key at all.
  defaults = {
    description = "Display Profiles",
    launcherRow = true,
  },

  -- A nested menu you navigate, insertSelected now rather than the retired enter. The
  -- rename costs nothing behaviourally, this level's own drill down and its Back row both
  -- go through host/stage's own intercept, the atom's real completion path, asked before
  -- Return, insertSelected, or a click alike are ever let through, so nothing here needs a
  -- private mechanism to keep the window open through a step any more. No pane, this
  -- plugin's own levels reserve no preview pane, and matcher stays false through
  -- presentation.matcher below and every child's own field, since each level's own supplier
  -- morphs its rows from the query rather than filtering a fixed list.
  -- Return applies the highlighted profile, and what else a profile offers is a verb of the
  -- actions pane alone, docs/PLAN-ACTION-PANEL.md. Rename and Delete apply to a captured profile
  -- only, since a curated one lives in displays.toml, and Delete asks first.
  surface = {
    context = "displayProfiles",
    primary = { action = "insertSelected", description = "Apply", icon = "apply" },
    extra = {
      { action = "showDisplays", description = "Displays", icon = "displays", section = "Profile",
        applies = "isProfile" },
      { action = "renameProfile", description = "Rename", icon = "rename", section = "Manage",
        applies = "isCaptured" },
      { key = "r", action = "deleteProfile", description = "Delete", icon = "delete", section = "Manage",
        applies = "isCaptured", confirm = "Delete this profile" },
    },
  },

  -- The presentation contract, contract v3, docs/BRIEF-CONTRACT-V3.md. rows and select are
  -- this plugin's own chooser.rows and chooser.select, plain closures assigned or defined on
  -- the chooser submodule exactly the way its show, placeholder, and every other public
  -- member already are, so every field below says call = dot, stated outright, never the
  -- bare string shorthand this contract allows everywhere else a member is not a
  -- presentation's own. placeholder resolves once, at register, to the top level's own
  -- static wording, every child level below it carrying its own instead, a plain field on a
  -- table built at runtime rather than something the registrar ever resolves. matcher is
  -- not declared, since the profile list is searched by the shared strategy. The capture row is pinned
  -- and so is never filtered away.
  presentation = {
    rows = { member = "chooser.rows", call = "dot" },
    select = { member = "chooser.select", call = "dot" },
    placeholder = { member = "chooser.placeholder", call = "dot" },
  },

  -- Configure alone leaves this plugin half wired. Start begins the screen watcher
  -- and its first reconcile, and the inspect and manage picker lives on the chooser
  -- submodule, which needs its own configure, for the view deps this root injects
  -- on top of the api this plugin's own configure already hands it, and its own
  -- start before it can be shown at all.
  -- Drawn on this plugin's own page in Olm Settings, reached from its switch in Plugins, since it
  -- names no section. The wait is laid over settleDelay before configure, so the engine reads it
  -- with no word of its own.
  settings = {
    { key = "settleDelay", at = { "settleDelay" }, title = "Settle Delay", kind = "number",
      min = 0.2, max = 5, step = 0.1, unit = "seconds", shipped = 1.5,
      detail = "How long to wait after the displays change before arranging them.",
      keywords = { "wait", "debounce", "monitor", "screen" } },
  },

  wiring = {
    { method = "start" },
    { target = "chooser", method = "configure" },
    { target = "chooser", method = "start" },
  },

  -- show lives on the chooser submodule as a plain dot called function, function M.show(),
  -- never a colon method, so open says so. surface is no longer declared, host/stage's own
  -- surfaceFor answering the five generic nav verbs now that presentation above exists, and
  -- M.refresh, this plugin's only other public member, was never routed through the nav
  -- registry to begin with, called only from this plugin's own screen watcher.
  registry = {
    row = { detail = "inspect and manage arrangements", icon = "profile" },
    open = { member = "chooser.show", call = "dot" },
    -- The submodule the actions pane's verbs, isProfile, isCaptured and the three on a
    -- profile, are answered by.
    surface = "chooser",
  },
}
