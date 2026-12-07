-- Obsidian, what it declares about itself.
--
-- A front end onto the Obsidian application, so the application is required rather than
-- optional. Without it there is no vault registry to read, no notes to list, and nothing
-- for a chosen row to open, which is the same answer Convert and TmuxSessions give for a
-- tool with no sensible fallback, the root leaves the plugin unwired rather than opening
-- a picker onto silence.
--
-- The feature set is deliberately the core loop the Alfred and Raycast integrations kept
-- after years of their own pruning, search notes and open them, create a note from the
-- typed words, and hand a full text search to Obsidian itself. Everything else those
-- tools grew, OCR capture, workspace switching, media search, plugin folder shortcuts,
-- was filler by their own maintainers' account and none of it ships here.
-- The one bundle this plugin fronts, written once and read twice below, the tool
-- locator and the launcher row's own icon, so the two cannot drift apart.
local BUNDLE = "md.obsidian"

return {
  -- The contract this manifest was written against, see apiVersion in docs/PLUGIN-CONTRACT.md.
  apiVersion = 1,

  about = {
    title = "Obsidian",
    description = "Search the notes in your Obsidian vaults and open one.",
    author = "Milos Djakovic",
    version = "0.1",
    license = "MIT",
  },

  -- The row icons, named by the rows and drawn by Olm.
  icons = {
    note = { emoji = "📝", sf = "doc.text" },
    new = { emoji = "➕", sf = "plus" },
    search = { emoji = "🔍", sf = "magnifyingglass" },
    obsidian = { emoji = "💎", sf = "diamond" },
  },

  needs = {
    -- Lifting the notes opened through this tool to the front of the resting order.
    -- Optional, and without it the order by modification time simply stands. Kept in
    -- ~/.olm/data/obsidian/recency.json, which Olm.app shares, step 7.9b.
    lib = {
      recency = { from = "recency", policy = "optional", file = true },
    },

    data = {
      stagePresent = { source = "root", policy = "optional",
        breaks = "the launcher row opens nothing, since show has no other way to reach " ..
                 "the shared stage" },
      -- The rescan runs a beat after the list opens rather than in front of it, so a
      -- landed rescan needs a way to repaint what is showing. Two words rather than one,
      -- the same composition FileSearch keeps, since the rows may be showing on the
      -- shared stage or hosted inside the launcher behind the ob alias, and each surface
      -- listens on its own word while ignoring the other's.
      redrawPresented = { source = "root", policy = "optional",
        breaks = "a rescan landing after the list opened never reaches the screen, so " ..
                 "the list shows what the previous scan held until it is closed and " ..
                 "opened again" },
      redraw = { source = "root", policy = "optional",
        breaks = "a note list hosted inside the launcher stops updating when a rescan " ..
                 "lands, so it shows whatever the previous scan held for as long as the " ..
                 "scope stays open" },
      -- The shared fuzzy scorer is deliberately NOT declared here. It is not a published
      -- root value, declaring it as one earns an owed error on every load, and this plugin
      -- no longer reads it at all, the shared search ranking its rows.
    },

    tools = {
      -- The application every chosen note opens in, and the owner of the vault registry
      -- this plugin reads to find notes at all. The locator is the bundle id, and
      -- init.lua carries the same id as its one concretion, so a rename fails visibly
      -- in both places rather than silently in one.
      { name = "obsidian", kind = "app", locator = BUNDLE, policy = "required",
        reason = "the application every chosen note opens in, and the owner of the vault registry this plugin reads to find notes at all",
        origin = { cask = "obsidian" } },
    },

    -- The registry Obsidian writes the first time a vault is opened, and the only way this
    -- plugin finds a note at all. A gate rather than a tool, since no package manager ships
    -- it and no script can create it, somebody has to open the application once.
    --
    -- It is declared here even though the plugin already handles its absence, showing one
    -- disabled row saying a vault has never been opened. That row is the right answer for
    -- somebody who opened the picker. This line is the answer for somebody who has just set
    -- up a machine and has not opened anything yet, which is when it is cheapest to fix.
    gates = {
      { name = "obsidian-vaults", kind = "manual",
        locator = "~/Library/Application Support/obsidian/obsidian.json",
        policy = "optional",
        reason = "the vault registry every note is found through, which nothing here can create",
        origin = { manual = "open a vault in Obsidian once, which is what writes the registry this plugin reads" } },
    },
  },

  -- Both halves of what makes this tool reachable by typing its word, so ob and a space
  -- scopes the launcher to the same rows the standalone list shows.
  provides = {
    rows = "rows",
    select = "select",
  },

  -- No leader and no key, deliberately. This tool is reached by typing, the launcher row
  -- or the ob alias, which is rung two of the interaction ladder, and a chord would spend
  -- a scarce key on something a typed word already reaches. A rowed tool with no chord of
  -- its own is an established shape here rather than a first.
  defaults = {
    description = "Obsidian",
    icon = "obsidian",
    aliases = { "ob", "obsidian" },
  },

  surface = {
    context = "obsidian",
    primary = { action = "insertSelected", description = "Open" },
    -- No extra bindings. Everything this plugin can do is an ordinary row you choose.
  },

  -- No matcher, so the list inherits the shared search, phase three of
  -- docs/PLAN-UNIFIED-SEARCH.md on 2026-10-17. It once opted out because its own word match
  -- filtered and ordered the notes by recency then modification time, and a second uniform
  -- pass would have fought that order and ranked the create and search rows away. Both are
  -- answered by fields now. The supplier hands every note over in the resting order, an
  -- excluded note is tier one, a note opened here carries its recency as a bonus that orders
  -- only equally good matches, and the create and search rows are pinned.
  presentation = {
    rows = { member = "rows", call = "dot" },
    select = { member = "select", call = "dot" },
    placeholder = { member = "placeholder", call = "dot" },
    onPresent = { member = "onPresent", call = "dot" },
    -- The most notes shown, cut after ranking, decided 2026-10-17, so a vault of thousands is
    -- styled two hundred rows at a time and the pinned rows are never cut.
    rowLimit = 200,
  },

  registry = {
    -- bundle puts the real application icon on the launcher row in place of the drawn
    -- icon, since a tool that fronts exactly one application reads fastest wearing that
    -- application's own face. The icon in defaults stays as the fallback everywhere an
    -- app icon cannot go.
    row = { detail = "search and open notes", bundle = BUNDLE,
      keywords = "notes, vault, markdown" },
    open = { member = "show", call = "dot" },
    scope = {
      -- No matcher, so the query scope ranks the same rows through the shared search.
      rows = { member = "rows", call = "dot" },
      run = { member = "select", call = "dot" },
      rowLimit = 200,
    },
  },
}
