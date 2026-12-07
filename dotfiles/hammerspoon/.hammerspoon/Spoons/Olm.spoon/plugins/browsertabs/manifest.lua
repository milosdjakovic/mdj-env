-- BrowserTabs, what it declares about itself.
--
-- The third of the prototype three because it fails differently again. It has providers
-- the root names and persisted per machine state, so it exercises the parts of the manifest
-- the other two do not.
return {
  -- The contract this manifest was written against, see apiVersion in docs/PLUGIN-CONTRACT.md.
  apiVersion = 1,

  about = {
    title = "Browser Tabs",
    description = "Find any open browser tab across your browsers and switch to it.",
    author = "Milos Djakovic",
    version = "0.1",
    license = "MIT",
  },

  -- The directory is browsertabs, one word, while the identity everywhere outside this
  -- folder, plugins.toml, the registry, the launcher row, is browserTabs.
  name = "browserTabs",

  -- The row icons, named by the rows and drawn by Olm. A tab row wears its browser's own
  -- application icon instead, a real picture and not a key, and names that application for a
  -- surface that cannot carry a picture, Olm.app's list.
  icons = {
    -- The Browsers action, which browsers the list reads, a window with others behind it.
    browsers = { emoji = "🗂️", sf = "macwindow.on.rectangle" },
    warn = { emoji = "⚠️", sf = "exclamationmark.triangle" },
    -- A permission macOS is holding back, the raised hand System Settings shows for Privacy and
    -- Security. The lock means a VPN's secure or not, never a permission.
    permission = { emoji = "✋", sf = "hand.raised" },
    ask = { emoji = "🔓", sf = "lock.open" },
    reading = { emoji = "⏳", sf = "clock" },
    none = { emoji = "🚫", sf = "nosign" },
    browsertabs = { emoji = "📑", sf = "rectangle.stack" },
  },

  needs = {
    -- Ordering the list by what you looked at last. A plain reusable mechanism, so it
    -- comes from lib rather than from a sibling plugin. Optional, and without it the
    -- resting order simply stands.
    lib = {
      -- limit is a cap on how many remembered tabs are kept, and it is declared rather than
      -- left off because a browser session is the one list here big enough for unbounded to
      -- mean something. The retired root passed two thousand and nothing carried it over, so
      -- the remembered order was left to grow with no ceiling at all.
      -- file = true keeps the order in recency.json under this plugin's own data directory since
      -- step 7.10b, so Olm.app's list reads and writes the same order, docs/DESIGN-APP-BROWSERTABS.md.
      recency = { from = "recency", policy = "optional", limit = 2000, file = true },
      -- Where the compiled permission probe is kept, lib/storage.lua's own cache root, since
      -- a build is regenerable and this plugin may not name a directory under HOME itself, and
      -- where browsers.json, the switches, lives since step 7.10b.
      storage = { from = "storage", policy = "required" },
    },
    tools = {
      { name = "osascript", kind = "system", locator = "/usr/bin/osascript", policy = "optional", unit = "jxa",
        reason = "runs the JXA that asks each browser for its open tabs",
        origin = { macos = "ships with the system" } },
      -- swiftc is absent on a fresh install until the command line tools go on, so this is not
      -- a macos origin the way the sibling lines above and below are, it is a thing to install
      -- rather than a thing already present, and the origin has to say so honestly.
      { name = "swiftc", kind = "system", locator = "/usr/bin/swiftc", policy = "optional", unit = "permissions",
        reason = "builds the helper that asks for automation permission per browser",
        origin = { ["xcode-clt"] = "xcode-select --install" } },
      -- Runtime, and separate from the test stage line below that happens to name the same
      -- binary. The permission surface opens the Automation pane by URL, which is the only
      -- route left once a browser has been refused, and that is a running feature rather than
      -- part of the harness.
      { name = "open", kind = "system", locator = "/usr/bin/open", policy = "optional", unit = "permissions",
        reason = "opening the Automation pane, the only way to undo a refused browser",
        origin = { macos = "ships with the system" } },
      -- Test only, so none of the four below ever reach an install proposal for someone who
      -- just wants the tool. Same separation the emoji dataset builders use. All four came from
      -- the integration harness's own beside file declaration rather than being invented here,
      -- and all four name that file as their unit.
      { name = "jq", kind = "path", policy = "optional", stage = "test", unit = "test/harness",
        reason = "reads every answer the integration harness gets back from the browsers",
        origin = { brew = "jq" } },
      -- The harness runs the browser adapters and the accessibility witness through osascript
      -- itself, in six of its own files, so it declares the tool rather than leaning on the jxa
      -- provider's runtime line above happening to name it. The tool would have been installed
      -- either way, since two other units declare it, and what was missing is the harness's own
      -- claim on it, which is what a person reads to know why it is needed.
      { name = "osascript", kind = "system", locator = "/usr/bin/osascript", policy = "optional",
        stage = "test", unit = "test/harness",
        reason = "runs the browser adapters and the accessibility witness that judges each round",
        origin = { macos = "ships with the system" } },
      -- The harness once carried each command to the agent as a URL and declared open for it. It
      -- does not any more, and lib/hs.sh says at length why, opening a URL goes through Launch
      -- Services, which takes focus, and focus is the very thing most of these rounds measure. The
      -- channel is files on both sides now and nothing in the harness activates anything. The
      -- declaration outlived the mechanism, which is what a declaration does when nothing checks
      -- it against the code, so it is gone rather than carried forward.
      { name = "ioreg", kind = "system", locator = "/usr/sbin/ioreg", policy = "optional", stage = "test", unit = "test/harness",
        reason = "asks the window server whether the screen is locked, which the accessibility layer cannot be trusted to report about itself",
        origin = { macos = "ships with the system" } },
      { name = "caffeinate", kind = "system", locator = "/usr/bin/caffeinate", policy = "optional", stage = "test", unit = "test/harness",
        reason = "holds the display awake for a run, since a suite drives the machine with synthesised events and the idle timer does not count those",
        origin = { macos = "ships with the system" } },
    },
    -- Safari carries its own bundle id inside its own provider file, so it needs nothing
    -- handed in. Chrome is different, the Chromium provider is a
    -- factory shared by five applications, so it is the one browser whose identity this
    -- plugin cannot know on its own.
    data = {
      -- Optional, and the breaks sentence below is the proof. It describes every other
      -- browser continuing to work with only Chrome left out, not the tool failing, and
      -- Safari is the default this ships enabled precisely because macOS guarantees it.
      -- Required would have blocked the whole plugin on a fresh install and taken Safari's
      -- tabs down with it, over an application that may well not be installed. The policy
      -- has to agree with the sentence.
      chromeBundleID = { source = "user", policy = "optional",
        breaks = "Every other browser keeps working, and Chrome alone stays out of the "
          .. "list until the bundle id is supplied, since the shared Chromium factory "
          .. "refuses to build without one" },

      -- Two root computed words, the trickle migration onto the shared stage. stagePresent
      -- is the hotkey door, reached through this plugin's own M.show. redrawPresented is the
      -- async status seam, an async tab listing and a permission read both asking to be
      -- redrawn once they land while this presentation, and no other, is what the stage is
      -- actually showing. stagePop went with the settings page on 2026-11-16, since no level of
      -- this tool is pushed any more. Both optional, both degrading
      -- to an inert press or a silently skipped redraw, never a crash, since a plugin asking
      -- before the stage's own configure has run is a wiring defect rather than a state a key
      -- press should silently swallow.
      stagePresent = { source = "root", policy = "optional",
        breaks = "this plugin's own leader key opens nothing, since M.show has no other way to reach the shared stage" },
      redrawPresented = { source = "root", policy = "optional",
        breaks = "an async tab listing, or a permission read, lands with nothing on screen following it, since neither has any other way to reach whatever is on screen" },
      -- Two live reads for the integration harness's `live` command only, the field text and the
      -- highlighted row on the shared stage. Nothing in the tool reads them while it runs.
      stageQuery = { source = "root", policy = "optional",
        breaks = "the integration harness can no longer read the live field before Return, so a query that never landed goes unseen until the wrong tab opens" },
      stageSelectedItem = { source = "root", policy = "optional",
        breaks = "the integration harness can no longer read the live highlighted row before Return, so a wrong top row goes unseen until the wrong tab opens" },
      leaderHeld = { source = "root", policy = "optional",
        breaks = "the integration harness can no longer trace the leader through a round or refuse to type while it is held, so a lost key up goes unseen until the token runs as chords" },
    },
  },

  provides = {
    rows = "rows",
    select = "select",
  },

  -- W reads as web, since B is the Books toggle and T the Stickies one.
  --
  -- `enabled` is the fresh install answer, Safari and Chrome, stated by Milos on 2026-11-16. A
  -- browser that is not installed is never running, so it is never scripted and raises no
  -- prompt, and on by default means on wherever it is installed. A browser added later starts
  -- off, since this list and not mere presence is what turns one on. The Browsers action in the
  -- actions pane switches each on or off.
  --
  -- `providers` is the shipped browser order, by name, and it belongs here rather than in the
  -- needs above because nothing outside this plugin has to know anything for it to work. The
  -- names are resolved against the providers directory by this plugin's own configure, so a
  -- person reordering the list, or dropping a browser they do not use, edits one line and needs
  -- no bundle id and no knowledge of which file answers to which word. Chrome is the one that
  -- only appears when its bundle id was supplied.
  --
  -- The order is not cosmetic. It is where each browser's tabs rest in the list before this tool
  -- has ever opened one, so it is the answer to what you see first on a fresh machine.
  defaults = {
    leader = "app",
    -- The open key, a bindings row whose action is open, on the leader above.
    bindings = { { action = "open", key = "W" } },
    description = "Browser Tabs",
    icon = "browsertabs",
    aliases = { "t", "tabs" },
    providers = { "safari", "chrome" },
    enabled = { "safari", "chrome" },
  },

  surface = {
    context = "browserTabs",
    -- insertSelected rather than the retired enter. The rename costs nothing behaviourally,
    -- this chooser's own drill down and its Back rows all go through host/stage's own
    -- intercept, the atom's real completion path, asked before Return, insertSelected, or a
    -- click alike are ever let through, so nothing here needs a private mechanism to keep
    -- the window open through a step any more.
    primary = { action = "insertSelected", description = "Select" },
    -- Which browsers the list reads, a setting of the tool, so a verb with choices rather than a
    -- settings row leading to a page, stated by Milos on 2026-11-16. Each choice says on, so it
    -- wears Olm's checkbox and flips where it stands, the level staying open. Its methods are on
    -- the chooser submodule, which registry.surface names.
    extra = {
      { action = "toggleBrowser", description = "Browsers", icon = "browsers", choices = "browserChoices" },
    },
    -- No matcher line. Every level of this tool searches through the shared default, the
    -- tab rows declaring their names, keywords and recency bonus for it to apply.
  },

  -- The presentation contract, contract v3, docs/BRIEF-CONTRACT-V3.md. rows and select are
  -- this plugin's own chooser.rows and chooser.select, plain closures assigned or defined on
  -- the chooser submodule exactly the way its show, placeholder, and every other public
  -- member already are, so every field below says call = dot, stated outright, never the
  -- bare string shorthand this contract allows everywhere else a member is not a
  -- presentation's own. placeholder resolves once, at register, to the tab list's own static
  -- wording, every child level below it carrying its own instead, a plain field on a table
  -- built at runtime rather than something the registrar ever resolves. onPresent starts the
  -- fresh listing M.show used to do inline before this plugin had a presentation to defer
  -- through instead, run on both doors, present and push alike.
  --
  -- No matcher, so the tab list inherits the shared search, phase three of
  -- docs/PLAN-UNIFIED-SEARCH.md on 2026-10-17. Each tab row says what it answers to, its title,
  -- its host and address as names and its browser as a keyword, and carries its recency as a
  -- bonus, chooser.lua's tabRow says why. The rows explaining an empty list and the permission
  -- rows leading it are pinned.
  --
  -- intercept answers a permission request, which stays on the list while macOS asks.
  presentation = {
    rows = { member = "chooser.rows", call = "dot" },
    select = { member = "chooser.select", call = "dot" },
    intercept = { member = "chooser.intercept", call = "dot" },
    placeholder = { member = "chooser.placeholder", call = "dot" },
    onPresent = { member = "chooser.onPresent", call = "dot" },
    -- onClose exists for one reason beyond the ordinary teardown every presentation may
    -- decline, clearing the plain showing flag plugins/browsertabs/test/agent.lua's own
    -- commands.showing reads through chooser.isShowing, the integration harness's one
    -- direct reach into this submodule's state, left untouched per the standing
    -- instruction that its own directory is not this migration's to edit.
    onClose = { member = "chooser.onClose", call = "dot" },
  },

  -- Configure alone leaves this plugin half wired. Start warms the permission probe so
  -- the first permission read is instant, and the picker itself lives on the chooser
  -- submodule, which needs its own configure and its own start before a tab can show.
  wiring = {
    { method = "start" },
    { target = "chooser", method = "configure" },
    { target = "chooser", method = "start" },
  },

  -- show is a colon method on this plugin's own root, obj:show(), so open takes the default
  -- call. scopeRows and activate both live on the chooser submodule as plain dot called
  -- functions, so the scope below says dot rather than taking the default. surface names the
  -- chooser submodule, which answers the Browsers action's browserChoices and toggleBrowser,
  -- host/stage's own surfaceFor answering the five generic nav verbs. The scope declares no
  -- matcher, so the query scope ranks the same tab rows against the typed rest through the
  -- shared search, exactly as the tab list does.
  registry = {
    row = {},
    open = "show",
    hosted = true,
    shortcut = "leader",
    surface = "chooser",
    scope = {
      rows = { member = "chooser.scopeRows", call = "dot" },
      run = { member = "chooser.activate", call = "dot" },
    },
  },
}
