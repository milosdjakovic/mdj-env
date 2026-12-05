-- Vpn, what it declares about itself.
--
-- One backend, Mullvad, plus the shared lift to front ordering service borrowed from lib so
-- the location list opens already sorted by what was used last. When Mullvad is absent the
-- list still opens, to one row naming the missing tool, so this plugin is safe to wire on
-- any machine.
--
-- Migrated onto the shared stage, phase three of the chooser stage build, the proving
-- consumer docs/BRIEF-HANDOFF.md decision eight names, chosen for being an ordinary shape,
-- a five function surface, one recency order, one async status refresh, no preview pane,
-- no private eventtap. It owns no chooser of its own any more and builds no window, its
-- presentation block below is the whole of what used to be a Chooser.new call and a hand
-- built surface adapter.
return {
  -- The contract this manifest was written against, see apiVersion in docs/PLUGIN-CONTRACT.md.
  apiVersion = 1,

  about = {
    title = "VPN",
    description = "Connect the VPN to a chosen location or disconnect it.",
    author = "Milos Djakovic",
    version = "0.1",
    license = "MIT",
  },

  -- The action glyphs. Connect is the closed lock and disconnect the open one, told apart by shape
  -- rather than by a green and a red circle, which read as one shape to a person who cannot tell
  -- the two colours apart. A Provider choice wears Olm's own radio pair, so none is declared
  -- here, and the warning triangle is something this machine cannot currently reach. The country flags on
  -- the location rows are not here, they are content derived from the location and the plugin
  -- hands them over as a table spec.
  icons = {
    connect = { emoji = "🔐", sf = "lock" },
    disconnect = { emoji = "🔓", sf = "lock.open" },
    settings = { emoji = "⚙️", sf = "gearshape" },
    warn = { emoji = "⚠️", sf = "exclamationmark.triangle" },
    loading = { emoji = "⏳", sf = "clock" },
    vpn = { emoji = "🌐", sf = "globe" },
  },

  needs = {
    -- Remembering the last used city, so the list opens already ordered by that. This
    -- said optional once, which promised the panel would still open and still connect
    -- with the resting order lost. The plugin's own configure does not honour that
    -- promise, it hard errors when opts.recency is nil, by its own comment's account
    -- deliberately, "rejected loudly rather than quietly ordering nothing." The code and
    -- its own stated intent agree with each other and disagree with this manifest, so the
    -- manifest is the one that was wrong. Required.
    --
    -- file = true keeps the order in recency.json under this plugin's own data directory since
    -- step 7.3b, so Olm.app's list reads and writes the same order, docs/DESIGN-APP-VPN.md.
    lib = {
      recency = { from = "recency", policy = "required", file = true },
      -- Where state.json lives, the chosen provider and the last place per backend, shared with
      -- Olm.app since step 7.3b. Optional, since without it both stay in the settings they were
      -- always kept in.
      storage = { from = "storage", policy = "optional" },
    },
    -- One entry per backend, each naming its own provider as the unit, which is what keeps
    -- a missing tool reporting the provider that wanted it rather than the whole plugin.
    -- Both are optional for the same reason, since a person is expected to have whichever
    -- VPN they actually pay for and not the other, and the plugin's own provider page shows
    -- an absent one as a state rather than failing over it.
    tools = {
      -- Both origins are manual rather than cask, because a VPN client is the clearest case
      -- of something a default install of this repository has no business putting on a
      -- machine. Whichever one a person pays for is the one they install, and the plugin
      -- already treats an absent backend as a state rather than failing over it, so the cost
      -- of not having either is a picker with nothing in it rather than an error.
      { name = "mullvad", kind = "path", policy = "optional", unit = "mullvad",
        reason = "the relay CLI behind every VPN control and location",
        origin = { manual = "the mullvad-vpn cask, installed by hand when this backend is wanted" } },
      { name = "ivpn", kind = "path", policy = "optional", unit = "ivpn",
        reason = "the CLI behind every VPN control and location on the IVPN backend",
        origin = { manual = "the ivpn cask, then src/setup-ivpn-permissions.sh so its daemon can start" } },
    },

    -- Two root computed words, phase three, both published for every presenting plugin to
    -- share under the same names rather than invented here, so declaring them is asking for
    -- vocabulary the root already speaks rather than proposing a word of this plugin's own.
    -- Neither breaks anything structural when absent, both degrade to a key or a status
    -- change that quietly does nothing, which is why both are optional.
    data = {
      stagePresent = { source = "root", policy = "optional",
        breaks = "this plugin's own leader key opens nothing, since M.show has no other way to reach the shared stage" },
      redrawPresented = { source = "root", policy = "optional",
        breaks = "the list stays on its last read status and location until the field is touched, since the daemon changing state no longer redraws whatever is on screen" },
    },
  },

  -- configure alone leaves this plugin with no engine. start resolves the tool's
  -- availability and wires the engine when it is present, so it is a real step beyond
  -- configure rather than an empty lifecycle method.
  wiring = {
    { method = "start" },
  },

  -- Scoped by the launcher, typing the alias and a space lists the same controls and
  -- locations the presentation does and choosing one does the same thing.
  provides = {
    rows = "rows",
    select = "select",
  },

  defaults = {
    leader = "app",
    -- The open key, a bindings row whose action is open, on the leader above.
    bindings = { { action = "open", key = "P" } },
    description = "VPN",
    icon = "vpn",
    aliases = { "v", "vpn" },
  },

  -- One flat list, the controls on top and every city below, so it takes the shared
  -- navigation and one verb of the actions pane alone. Provider picks the backend that drives
  -- the list, a choice of a few rather than a page of its own, docs/PLAN-ACTION-PANEL.md. It
  -- names no applies, since a backend can be switched from any row, the missing tool row
  -- included, which is what keeps that row from being a dead end. providerChoices and
  -- switchProvider are colon methods on this plugin's root, which the root reaches with no
  -- registry.surface named, the same lookup every verb here falls back to.
  surface = {
    context = "vpn",
    primary = { action = "insertSelected", description = "Confirm" },
    extra = {
      { action = "switchProvider", description = "Provider", icon = "settings",
        choices = "providerChoices" },
    },
  },

  -- The presentation contract, BRIEF-STAGE.md version one, docs/BRIEF-HANDOFF.md decision
  -- three. rows and select are this plugin's own M.rows and M.select, the identical members
  -- provides above already names, since the merged control and location list the old
  -- Chooser.new block read from is exactly what the stage wants too, there was never a
  -- second list to build. placeholder resolves once, at register time, to whatever M's own
  -- placeholder member currently answers, which depends on the availability this plugin's
  -- own start already resolved by then. onPresent, added in the phase three review's own
  -- second finding, names M.onPresent, the fetch M.show used to start directly before this
  -- plugin owned no window to reveal, now run whenever the stage makes this presentation
  -- current through either door rather than only the hotkey one, never blocking either one,
  -- phase three review finding eleven, since M.onPresent draws from whatever M.prepare last
  -- read and only then kicks its own reads off the main thread.
  --
  -- Every member here is written the table form with call stated outright, dot, since every
  -- function this plugin exposes is dot called, never the bare string shorthand this
  -- contract still allows everywhere else, phase three review's own residue on finding four.
  -- A presentation member is the one place in the whole contract that refuses a call kind
  -- left to default, since a wrong default here would not raise, it would call M.rows with
  -- this plugin's own module table where the typed query belongs and shift every argument
  -- after it along by one. Every member is also checked to actually resolve on this plugin's
  -- own module at register, lib/registrar.lua's own refusal, so either mistake here would
  -- keep this whole tool out of the catalogue, loudly, rather than open to a silently wrong
  -- or a silently empty list.
  presentation = {
    rows = { member = "rows", call = "dot" },
    select = { member = "select", call = "dot" },
    placeholder = { member = "placeholder", call = "dot" },
    onPresent = { member = "onPresent", call = "dot" },
  },

  -- show, and every scope action below, are plain dot called functions on this plugin's own
  -- root, never colon methods, so every one of them says call = dot rather than taking the
  -- default. scopeRows is the one member this plugin's own module did not use to expose. It
  -- joins M.prepare and M.rows exactly the way M.show already does either side of revealing
  -- its own list, and it takes a second argument, redraw, since a scope has no chooser of
  -- its own to refresh once the fetch answers. Olm hands that callback over so this plugin
  -- still never learns a launcher exists, closing the one real cross plugin coupling the
  -- retired root's own registration carried, spoon.Vpn's scope calling spoon.Launcher:refresh()
  -- directly. This whole block is unchanged by the migration, decision eight, its scope stays
  -- exactly as is.
  --
  -- surface, no longer declared. It used to be true, the plugin root itself, since M carried
  -- isShowing, selectNext, selectPrev, insertSelected, and hide directly. All five are gone
  -- now, deleted along with the Chooser.new block that gave them something to answer for, so
  -- there is nothing left here for a caller to find. The composition root routes a presenting
  -- plugin's own navigation through the shared stage instead, once presentation above exists
  -- for it to ask for, so this field would be dead weight rather than a second answer.
  registry = {
    row = {},
    open = { member = "show", call = "dot" },
    hosted = true,
    shortcut = "leader",
    scope = {
      rows = { member = "scopeRows", call = "dot" },
      run = { member = "select", call = "dot" },
    },
  },
}
