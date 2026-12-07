-- The dry contract gate. Catches a bad plugin declaration at build time, with plain lua,
-- never Hammerspoon, so a builder agent who cannot start one stops shipping a mistake that
-- today only surfaces at the next live reload. docs/REVIEW-TRICKLE.md's own findings H1 and
-- H2 are the canonical examples this gate exists to have caught before either ever reached a
-- review, a presentation member naming a function that does not exist, and a root sourced
-- word nobody publishes.
--
-- THE SPLIT, the same one dependencies-collect.lua and dependencies-collect already use.
-- Finding files is what a shell is good at, reading and checking Lua is what Lua is good at,
-- so drygate.sh finds every manifest.lua under plugins/ and host/ and hands the paths over
-- as arguments, and this file never touches the filesystem beyond loadfile and io.open on a
-- path it was already given.
--
-- THE FOUR CHECKS, and where each one's answer actually comes from.
--
-- One, every manifest loads as pure data and satisfies the contract shape. loadfile plus
-- pcall, then the same small set of fields lib/plugins.lua's own readOne checks are tables
-- when present. Mirrored rather than called, since that module's own directory walking goes
-- through hs.fs, which this gate has no reason to stub when the shell already found every
-- path, and its readOne is not exposed for calling in isolation. If its own SHAPE table ever
-- grows a field this mirror does not know about, this one check quietly stops covering that
-- field, the one honest cost of not sharing it directly.
--
-- Two, every member path a manifest declares, presentation, registry, scope, wiring,
-- resolves to a real function on the module the plugin's own init.lua actually builds,
-- loaded once here under test/drygate-hsstub.lua's stub. Presentation reuses
-- lib/registrar.lua's own obj.validatePresentation outright, the exact rule a live reload
-- already applies, refactored out of obj.describe for this file to call, seam marked in
-- that file's own comments. registry.open, a command's own fn, and every scope member reuse
-- the same file's obj.memberSpec and obj.memberResolves directly, since obj.describe itself
-- never checks those eagerly, by its own documented design, they resolve lazily at call time
-- in the live config and answer nil in silence rather than refuse anything, which is exactly
-- the gap this gate closes ahead of a reload rather than after one. wiring mirrors
-- lib/wire.lua's own targetOf and its method lookup, small enough and local enough inside
-- that file to write again here rather than to justify exposing.
--
-- Three, every needs.data entry naming source root is checked against
-- test/drygate-composewords.lua's own structured scan of root/compose.lua, which names its
-- own limits in its own header rather than here.
--
-- Four, call kinds and the type guards, fit, previewPaneWidth, and a scope or presentation
-- matcher against the real Chooser.matchers table, all ride along inside check two, since
-- lib/registrar.lua's own obj.validatePresentation already makes every one of those checks
-- as part of resolving a presentation, and lib/registry.lua's own register call, reused
-- wholesale rather than reimplemented, makes the rest, a row's own category, a scope's own
-- required rows and run, a shortcut naming leader or global, apiVersion equality, all
-- refused in the identical words a live reload would refuse them in.
--
-- WHAT COUNTS AS WHAT. A FINDING is a proven contract violation and is what makes this
-- script exit nonzero, unless it is also named in test/drygate-accepted.txt, one line
-- naming the exact finding text and the reason a person verified it by hand, in which case
-- it still prints, as its own ACCEPTED line, and stops counting. An accepted line that
-- stops matching any finding this run is itself a finding, so that file cannot rot into a
-- list nobody rechecks. A WARNING is informational, the one example today being a
-- presenting plugin whose declared surface.context diverges from its own identity, which
-- the live registrar itself only ever warns about rather than refuses, so this gate answers
-- it the same way. An UNKNOWN means a plugin's own module would not load, or would not
-- configure, under the stub at all, so every check needing that real module is skipped for
-- it and said so once, rather than guessed at as a pass or reported as a false failure. An
-- honest unknown beats a false green, and by default an unknown does not fail the gate any
-- more than a warning does, since it names a limit of this gate rather than a defect in a
-- manifest. DRYGATE_STRICT=1 in the environment, drygate.sh's own --strict, is the harder
-- stance for whoever wants it, promoting every unknown to a failure too.
--
-- A CLEAN TREE EXITS ZERO. That is the entire point of the accepted file and of leaving an
-- unknown unpunished by default, a gate that a clean tree still turns red gets ignored
-- within a week, and an ignored gate protects nothing. Exit nonzero must mean something
-- changed for the worse, never that this gate is merely being run.
--
-- A finding already reusing lib/registrar.lua's own wording is printed exactly as that file
-- would print it, "registrar refused '<name>', ...". A finding this gate makes on its own,
-- the eager member checks describe itself never makes, and wiring, reads "dry gate refused
-- '<name>', ..." in the identical voice, so a reader can tell at a glance whether a given
-- line would also appear in a live reload's own console the moment it happens, or is this
-- gate catching something ahead of one.

local scriptDir = debug.getinfo(1, "S").source:sub(2):match("(.*/)")

local spoonDir = arg[1]
if not spoonDir then
  io.stderr:write("usage: lua drygate.lua <Olm.spoon dir> <manifest.lua path> [more paths...]\n")
  os.exit(2)
end
if spoonDir:sub(-1) ~= "/" then spoonDir = spoonDir .. "/" end

local manifestPaths = {}
for i = 2, #arg do manifestPaths[#manifestPaths + 1] = arg[i] end

-- A clean tree exits zero, loudly checkable, is the whole contract this gate exists to
-- keep. Read before a gate that exits nonzero on a clean tree ever gets ignored within a
-- week, which is worse than not running one at all, since a red light nobody trusts stops
-- being a signal. strict is the harder stance for whoever wants it, promoting an honest
-- unknown to a failure, off by default because an unknown is a limit of this gate rather
-- than a defect in a manifest.
local strict = os.getenv("DRYGATE_STRICT") == "1"

----------------------------------------------------------------------------------------
-- Findings, and the accepted findings file beside this one.
--
-- A finding verified by hand and genuinely not worth blocking on, a host's own
-- needs.data word against test/drygate-composewords.lua's own documented blind spot
-- being the seed case, is named in test/drygate-accepted.txt rather than silenced by
-- editing this file, one line per accepted finding, the exact text this gate would
-- otherwise print, then " | " then the reason a person checked it by hand. An accepted
-- finding still prints, as its own line, so accepting one is never silent, it only stops
-- counting toward the exit code.
--
-- Matching is EXACT text, on purpose. A softer match, a substring or a pattern, would let
-- one accepted line quietly cover a second, different problem that happens to share a
-- word, which is worse than making someone re paste a line. The cost of exactness is
-- pointed the other way on purpose too, an accepted line that stops matching anything this
-- run, because the finding's own wording changed or the underlying question is now
-- answered differently, is ITSELF a finding, so the file cannot rot into a growing list of
-- lines nobody rechecks. Removing or rewording an accepted line is the fix, both are one
-- edit to a file this gate already reads.
local acceptedPath = scriptDir .. "drygate-accepted.txt"
local acceptedReason, acceptedSeen = {}, {}
do
  local f = io.open(acceptedPath, "r")
  if f then
    for line in f:lines() do
      local trimmed = line:match("^%s*(.-)%s*$")
      if trimmed ~= "" and trimmed:sub(1, 1) ~= "#" then
        local text, reason = trimmed:match("^(.-)%s*|%s*(.+)$")
        if text and reason and text ~= "" then
          acceptedReason[text] = reason
          acceptedSeen[text] = false
        end
      end
    end
    f:close()
  end
end

local findings, warnings, unknowns, accepted = {}, {}, {}, {}

local function finding(line)
  if acceptedReason[line] then
    acceptedSeen[line] = true
    accepted[#accepted + 1] = string.format("accepted, %s (%s)", line, acceptedReason[line])
  else
    findings[#findings + 1] = line
  end
end
local function warning(line) warnings[#warnings + 1] = line end
local coverageLines = {}
local function unknown(dir, reason)
  unknowns[#unknowns + 1] = string.format("dry gate, '%s', unknown, %s", dir, reason)
end

----------------------------------------------------------------------------------------
-- The stub, and the pure lua collaborators this gate reuses rather than reimplements.
----------------------------------------------------------------------------------------

local hsstub = dofile(scriptDir .. "drygate-hsstub.lua")
hsstub.install(spoonDir)

local function loadPure(relPath)
  local chunk, err = loadfile(spoonDir .. relPath)
  if not chunk then
    io.stderr:write("drygate could not load " .. relPath .. ", " .. tostring(err) .. "\n")
    os.exit(2)
  end
  return chunk()
end

local registrarLib = loadPure("lib/registrar.lua")
-- Only for checkHeader, which is pure. Called rather than mirrored, so the apiVersion and
-- about rules this gate enforces are the very ones the live load enforces.
local pluginsLib = loadPure("lib/plugins.lua")
local registryLib = loadPure("lib/registry.lua")
local defaultsLib = loadPure("lib/defaults.lua")
local matchersLib = loadPure("lib/chooser/match.lua")
local composeWords = dofile(scriptDir .. "drygate-composewords.lua")

local rootWords, wordProblems = composeWords.published(spoonDir .. "root/compose.lua")
for _, p in ipairs(wordProblems or {}) do
  finding("dry gate, root/compose.lua, " .. p
    .. ", so check three cannot compare against this table's own words")
end
rootWords = rootWords or {}

local apiVersion
do
  local f = io.open(spoonDir .. "init.lua", "r")
  if f then
    local text = f:read("a")
    f:close()
    apiVersion = tonumber(text:match("obj%.apiVersion%s*=%s*(%-?%d+)"))
  end
  if not apiVersion then
    finding("dry gate, init.lua, no 'obj.apiVersion = <number>' found, "
      .. "so the apiVersion checks cannot run")
  end
end

----------------------------------------------------------------------------------------
-- Check one. Every manifest loads as pure data and satisfies the contract shape.
----------------------------------------------------------------------------------------

-- Mirrors lib/plugins.lua's own SHAPE table, see this file's own header for why this is a
-- mirror rather than a call.
local SHAPE = {
  needs = "table", provides = "table", defaults = "table", surface = "table",
  registry = "table", presentation = "table", wiring = "table",
}

local manifestsByDir = {}
local identityOfDir = {}
local pathOfDir = {}
local dirOfIdentity = {}

for _, path in ipairs(manifestPaths) do
  local dir = path:match("([^/]+)/manifest%.lua$") or path
  local chunk, loadErr = loadfile(path)
  if not chunk then
    finding(string.format("dry gate refused '%s', its manifest would not load, %s", dir, tostring(loadErr)))
  else
    local ok, value = pcall(chunk)
    if not ok then
      finding(string.format("dry gate refused '%s', its manifest errored while loading, %s", dir, tostring(value)))
    elseif type(value) ~= "table" then
      finding(string.format("dry gate refused '%s', its manifest returned %s rather than a table", dir, type(value)))
    else
      local shapeOk = true
      if value.name ~= nil and type(value.name) ~= "string" then
        finding(string.format("dry gate refused '%s', its manifest name is a %s rather than a string", dir, type(value.name)))
        shapeOk = false
      end
      for field, want in pairs(SHAPE) do
        local got = value[field]
        if got ~= nil and type(got) ~= want then
          finding(string.format("dry gate refused '%s', its manifest %s is a %s rather than a %s", dir, field, type(got), want))
          shapeOk = false
        end
      end
      local headerErr = pluginsLib.checkHeader(value, apiVersion)
      if headerErr then
        finding(string.format("dry gate refused '%s', its manifest %s", dir, headerErr))
        shapeOk = false
      end

      local identity = (type(value.name) == "string" and value.name) or dir
      local already = dirOfIdentity[identity]
      if already then
        finding(string.format(
          "dry gate refused '%s', identity '%s' is also declared by '%s', both ignored",
          dir, identity, already))
        finding(string.format(
          "dry gate refused '%s', identity '%s' is also declared by '%s', both ignored",
          already, identity, dir))
        manifestsByDir[already] = nil
        identityOfDir[already] = nil
        pathOfDir[already] = nil
      else
        dirOfIdentity[identity] = dir
        manifestsByDir[dir] = value
        identityOfDir[dir] = identity
        pathOfDir[dir] = path
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Load every surviving plugin's real module, under the stub, once, then attempt its own
-- configure, so check two and the registry side of check four resolve a member path
-- against the module the way it actually ends up, not the way dofile alone leaves it. Many
-- real tools assemble self.rows, self.select, self.open, exactly what check two goes
-- looking for, INSIDE their own configure rather than at module load, MenuSearch among
-- them, lib/registrar.lua's own comments describe the discipline at length. Checking only
-- the pre configure shape would report every one of those as unresolved, which is this
-- gate asking the wrong question rather than a real finding.
----------------------------------------------------------------------------------------

-- Loaded once, cached by lib name, so ten plugins asking for the same lib capability cost
-- one load rather than ten. A lib module that fails to load under the stub degrades every
-- plugin that named it to unknown rather than raising the whole gate down, the identical
-- honesty this file already keeps for a plugin's own module.
local libCache = {}
local function loadLib(modName)
  if libCache[modName] ~= nil then return libCache[modName] end
  local ok, modOrErr = pcall(loadfile, spoonDir .. "lib/" .. modName .. ".lua")
  local mod
  if ok and modOrErr then
    local okRun, result = pcall(modOrErr)
    if okRun then mod = result end
  end
  -- The storage lib refuses every path question until its roots are configured, and the live
  -- composition root configures them before any plugin's configure runs, so a plugin that
  -- asks for its directory at configure is correct and would still read here as one this
  -- gate cannot check. Two throwaway roots stand in, pure string work in that lib and no disk,
  -- which is exactly the part of the root every plugin declaring storage is entitled to.
  if modName == "storage" and mod and type(mod.configure) == "function" then
    pcall(mod.configure, { cacheRoot = "/tmp/olm-drygate/cache", olmRoot = "/tmp/olm-drygate/data" })
  end
  libCache[modName] = mod or false
  return mod
end

-- The opts table wire.lua's own optionsFor would hand this plugin's configure, built as
-- generously as this gate can manage without a real composition root. defaults.lua's own
-- merge is not used here on purpose, unlike a live reload this gate has no root override
-- layer to merge against, so a fresh install's own defaults ARE the effective values.
-- Every ambient service, ever field a sibling need or a piece of the person's own
-- configuration would have supplied, is a fresh autostub, present so an early guard on
-- shape passes, harmless so nothing it does once called touches anything real, since
-- hs itself is the identical stub underneath. A field this gate could not honestly build
-- at all is simply left absent, so a configure that genuinely required it raises, and that
-- raise degrades this plugin to unknown rather than being reported as a false finding.
local function buildOpts(manifest)
  local opts = {}
  for k, v in pairs(manifest.defaults or {}) do opts[k] = v end

  if manifest.surface then
    opts.chooser = opts.chooser or hsstub.autostub()
    opts.theme = opts.theme or hsstub.autostub()
    opts.placeholder = opts.placeholder or ""
    if manifest.surface.matcher ~= nil then
      opts.matcher = manifest.surface.matcher ~= false and matchersLib[manifest.surface.matcher] or false
    else
      -- A real number rather than an autostub, since a matcher is called and its answer is
      -- routinely compared or sorted, `score > 0`, `table.sort(rows, function(a, b) return
      -- a.score > b.score end)`, and a table there raises on the comparison rather than on
      -- anything this gate actually wants to know about.
      opts.matcher = function() return 0 end
    end
    -- The preview pane a pane declaring surface earns, lib/wire.lua's own grant. An autostub
    -- answers another one when called, so a plugin making its pane at configure gets one.
    if manifest.surface.previewPane then opts.previewPane = hsstub.autostub() end
  end
  if manifest.needs and manifest.needs.tools then
    opts.deps = hsstub.autostub()
  end
  opts.log = hsstub.autostub()
  opts.after = function() end

  for field, decl in pairs((manifest.needs or {}).lib or {}) do
    local modName, member
    if type(decl) == "table" then
      modName, member = decl.from or decl.module, decl.member
      if modName and not member then
        local a, b = tostring(modName):match("^([^.]+)%.(.+)$")
        if a then modName, member = a, b end
      end
    elseif type(decl) == "string" then
      modName, member = decl:match("^([^.]+)%.(.+)$")
      modName = modName or decl
    end
    local mod = modName and loadLib(modName)
    if mod then
      if member then
        local fn = mod[member]
        if type(fn) == "function" and (type(decl) ~= "table" or decl.call ~= "dot") then
          opts[field] = function(...) return fn(mod, ...) end
        else
          opts[field] = fn
        end
      else
        opts[field] = mod
      end
    end
  end

  -- needs.data cannot be answered with real data, this gate has no person's own
  -- configuration and no earlier composed root value to hand over, so every declared field
  -- gets an empty table, generous enough to pass a bare presence guard, `if not
  -- opts.storage then error(...)`, and, unlike an autostub, safe under `ipairs` or `pairs`,
  -- which an autostub answers forever, the concrete failure a handful of real configure
  -- calls hit while this file was being built, an opts field the plugin walks as a list it
  -- expects to run out.
  --
  -- An optional field is the exception and is left absent. Optional is the manifest's own
  -- promise that the plugin runs without the value, which is how lib/plugins.lua's own
  -- obj.data reads the policy, required unless it says otherwise, and absent is exactly what
  -- lib/wire.lua's own optionsFor delivers for an optional field nobody supplied, a fresh
  -- install with nothing in the person's config, or a root word whose host is switched off.
  -- An empty table is not always wrong, several optional fields are tables, but for one that
  -- is a string or a host object it is a state no real load reaches, and handing one over
  -- measured as two false unknowns, a Chrome bundle id read as present and handed to a factory
  -- that wants a string, and a stage read as present and asked for a method it does not have.
  -- Absent puts configure on the path the manifest's own breaks sentence describes.
  --
  -- The trade. An optional root word is present on every live load, yet this checks the
  -- degraded configure path without it. A member a plugin assigns only when such a value is
  -- present would therefore show here as a finding that is false but loud, never as a silent
  -- pass, and none does on this tree today.
  for field, decl in pairs((manifest.needs or {}).data or {}) do
    local optional = type(decl) == "table" and decl.policy == "optional"
    if opts[field] == nil and not optional then opts[field] = {} end
  end

  return opts
end

local modules = {}     -- identity -> loaded, configured module table
local moduleErr = {}   -- dir -> reason, when load or configure did not produce a usable module

for dir, manifest in pairs(manifestsByDir) do
  local initPath = pathOfDir[dir]:gsub("manifest%.lua$", "init.lua")
  local mod, err = hsstub.loadModule(initPath)
  if not mod then
    moduleErr[dir] = err
  else
    local ok, confErr = hsstub.configureModule(mod, buildOpts(manifest))
    if ok then
      modules[identityOfDir[dir]] = mod
    else
      moduleErr[dir] = "loaded, but its own configure raised under this gate's stub opts, "
        .. tostring(confErr)
    end
  end
end

----------------------------------------------------------------------------------------
-- Checks two, three, and four, per plugin.
----------------------------------------------------------------------------------------

--- One member declaration, checked against a real, loaded module by lib/registrar.lua's own
--- rule, exposed as obj.memberSpec and obj.memberResolves. Used here for every member path
--- obj.describe itself never checks eagerly, registry.open, a command's own fn, and every
--- scope member, which resolve lazily at call time in the live config and answer nil in
--- silence there rather than refuse anything, docs/BRIEF ... the exact gap this gate closes
--- ahead of a reload.
local function checkMember(dir, identity, fieldPath, spec, mod)
  if spec == nil then return end
  local member = registrarLib.memberSpec(spec)
  if member == nil then return end
  if not registrarLib.memberResolves(mod, member) then
    finding(string.format(
      "dry gate refused '%s', its %s names '%s', which does not resolve to a function on the real module",
      identity, fieldPath, tostring(member)))
  end
end

--- registry.open and every registry.scope member, none of
--- which lib/registrar.lua's own obj.describe checks eagerly today.
local function checkRegistryMembers(dir, identity, manifest, mod)
  local reg = manifest.registry
  if type(reg) ~= "table" then return end
  checkMember(dir, identity, "registry.open", reg.open, mod)
  -- A row's detail is display text when it is a string and a lazily resolved member when it
  -- is a table, so only the table form is checked, a bare string here being words and never
  -- a member name. A typo in the table form otherwise costs a live subtitle silently, the
  -- launcher falling back to the static one with no line anywhere.
  if type(reg.row) == "table" and type(reg.row.detail) == "table" then
    checkMember(dir, identity, "registry.row.detail", reg.row.detail, mod)
  end
  if type(reg.scope) == "table" then
    local s = reg.scope
    checkMember(dir, identity, "registry.scope.rows", s.rows, mod)
    checkMember(dir, identity, "registry.scope.run", s.run, mod)
    checkMember(dir, identity, "registry.scope.peek", s.peek, mod)
    checkMember(dir, identity, "registry.scope.redirect", s.redirect, mod)
    checkMember(dir, identity, "registry.scope.act", s.act, mod)
    checkMember(dir, identity, "registry.scope.guard", s.guard, mod)
    if type(s.verbs) == "table" then
      for action, verbSpec in pairs(s.verbs) do
        checkMember(dir, identity, "registry.scope.verbs." .. tostring(action), verbSpec, mod)
      end
    end
  end
end

--- provides.launcherRows and provides.launcherRun, the two members a plugin offers the
--- launcher's own catalog. The composition root resolves both lazily through the registrar's
--- own door and names one that resolves to nothing on its console, which is after a reload, so
--- this asks the same question ahead of one.
local function checkLauncherMembers(dir, identity, manifest, mod)
  local provides = manifest.provides
  if type(provides) ~= "table" then return end
  checkMember(dir, identity, "provides.launcherRows", provides.launcherRows, mod)
  checkMember(dir, identity, "provides.launcherRun", provides.launcherRun, mod)
end

--- The retired manifest fields, registry.commands, defaults.key, defaults.mods, and since phase 6
--- of the keymap plan provides.bindings, provides.cheatSheetSections and
--- provides.launcherAppDetails, through
--- lib/registrar.lua's own retiredFields, the rule the root applies at every load, so a manifest
--- written to the old contract is named here before a reload rather than losing a key in silence.
--- Needs no module, since it reads manifest data alone.
local function checkRetired(dir, identity, manifest)
  for _, problem in ipairs(registrarLib.retiredFields(identity, manifest)) do
    finding(string.format("dry gate refused '%s', %s", identity, problem.why))
  end
end

--- provides.actions, what a plugin can run, fixed in code or built from its own data. It goes
--- through lib/registrar.lua's own validateActions, the identical rule the root applies once
--- wiring has run, asked here against the module this gate configured, so a malformed descriptor
--- is refused here in the words a live load uses.
local function checkActions(dir, identity, manifest, mod)
  local provides = manifest.provides
  if type(provides) ~= "table" then return end
  if provides.actions ~= nil then
    local _, _, problems = registrarLib.validateActions(identity, manifest, mod)
    for _, problem in ipairs(problems) do
      finding(string.format("dry gate refused '%s', %s, %s", identity, problem.where, problem.why))
    end
  end
end

--- manifest.wiring, mirroring lib/wire.lua's own targetOf and its method lookup, call.lua
--- lines this gate never touched since neither is exposed and both are small enough to
--- write again here than to justify a seam for. Absent target means the plugin root, a
--- string names a submodule, and every step needs a real function at the far end, the
--- identical two facts lib/wire.lua's own stage three checks at the moment it actually runs
--- a step rather than ahead of one.
local function checkWiring(dir, identity, manifest, mod)
  if type(manifest.wiring) ~= "table" then return end
  for i, step in ipairs(manifest.wiring) do
    if type(step) ~= "table" or type(step.method) ~= "string" or step.method == "" then
      finding(string.format(
        "dry gate refused '%s', its wiring step %d has no method naming a string to call",
        identity, i))
    else
      local recv = mod
      local targetOk = true
      if step.target ~= nil then
        if type(step.target) ~= "string" or type(mod[step.target]) ~= "table" then
          targetOk = false
          finding(string.format(
            "dry gate refused '%s', its wiring step %d names target '%s', which has no submodule by that name on the real module",
            identity, i, tostring(step.target)))
        else
          recv = mod[step.target]
        end
      end
      if targetOk and type(recv[step.method]) ~= "function" then
        finding(string.format(
          "dry gate refused '%s', its wiring step %d has no %s to call%s",
          identity, i, step.method, step.target and (" on " .. step.target) or ""))
      end
    end
  end
end

--- needs.data entries naming source root, checked against test/drygate-composewords.lua's
--- own structured scan of root/compose.lua. Needs no module, since needs.data is manifest
--- data through and through.
local function checkRootWords(dir, identity, manifest)
  local dataFields = (manifest.needs or {}).data
  if type(dataFields) ~= "table" then return end
  for field, decl in pairs(dataFields) do
    if type(decl) == "table" and decl.source == "root" and not rootWords[field] then
      finding(string.format(
        "dry gate found '%s' declaring needs.data.%s with source root, and '%s' does not "
          .. "appear in this gate's structural scan of root/compose.lua, verify by hand "
          .. "before treating this as settled, see test/drygate-composewords.lua's own "
          .. "header for what that scan can and cannot see",
        identity, field, field))
    end
  end
end

for dir, manifest in pairs(manifestsByDir) do
  local identity = identityOfDir[dir]
  local mod = modules[identity]

  checkRootWords(dir, identity, manifest)
  checkRetired(dir, identity, manifest)

  local launcherMembers = type(manifest.provides) == "table"
    and (manifest.provides.launcherRows ~= nil or manifest.provides.launcherRun ~= nil)
  local actionMembers = type(manifest.provides) == "table"
    and manifest.provides.actions ~= nil
  local needsModule = (manifest.registry ~= nil) or (manifest.presentation ~= nil)
    or (type(manifest.wiring) == "table" and #manifest.wiring > 0) or launcherMembers
    or actionMembers

  if needsModule and not mod then
    unknown(dir, string.format(
      "its module did not load under the dry gate's stub (%s), so its presentation, "
        .. "registry, scope, wiring and action member paths could not be checked",
      moduleErr[dir] or "no reason recorded"))
  else
    -- Presentation without a registry block never reaches obj.describe at all, since that
    -- function declines to build anything when neither a manifest.registry nor a root
    -- override exists for this identity, docs/PLUGIN-CONTRACT.md's own registry section,
    -- "a plugin naming neither is quietly not a registration". No manifest in this tree
    -- does that today, every one that presents also registers, but a manifest that someday
    -- did would otherwise have its presentation silently unchecked, so it is checked
    -- directly here rather than only through the door describe already owns below.
    if manifest.presentation ~= nil and manifest.registry == nil then
      local logs = {}
      registrarLib.validatePresentation(dir, identity, manifest, { [identity] = mod }, {
        log = function(level, msg) logs[#logs + 1] = { level = level, msg = msg } end,
        matchers = matchersLib,
      })
      for _, entry in ipairs(logs) do
        if entry.level == "w" then warning(entry.msg) else finding(entry.msg) end
      end
    end

    if manifest.registry ~= nil then
      local logs = {}
      local plan = {
        identity = { [dir] = identity },
        effective = { [dir] = manifest.defaults or {} },
      }
      local descriptor = registrarLib.describe(dir, plan, { [identity] = mod },
        { [dir] = manifest }, {}, apiVersion, {
          merge = defaultsLib.merge,
          matchers = matchersLib,
          log = function(level, msg) logs[#logs + 1] = { level = level, msg = msg } end,
        })
      for _, entry in ipairs(logs) do
        if entry.level == "w" then warning(entry.msg) else finding(entry.msg) end
      end

      if descriptor then
        local registryLogs = {}
        local reg = registryLib.new({
          apiVersion = apiVersion or -1,
          log = { w = function(msg) registryLogs[#registryLogs + 1] = msg end },
        })
        local ok = reg.register(descriptor)
        if not ok then
          for _, msg in ipairs(registryLogs) do finding(msg) end
        end
      end

      checkRegistryMembers(dir, identity, manifest, mod)
      checkWiring(dir, identity, manifest, mod)
    elseif manifest.presentation == nil and type(manifest.wiring) == "table" then
      -- A plugin with no registry and no presentation but wiring steps of its own, a bare key
      -- binder for one, still has those steps checked, since checkWiring only needs the module.
      checkWiring(dir, identity, manifest, mod)
    end
    if launcherMembers then checkLauncherMembers(dir, identity, manifest, mod) end
    if actionMembers then checkActions(dir, identity, manifest, mod) end
  end
end

----------------------------------------------------------------------------------------
-- Five, the typography rule. A font name, a text size or a line height written by hand
-- outside lib/ui is drift from the kit's roles, the way a hex value written into a tool's
-- config is drift from the palette, so every Lua file under the spoon but the kit itself
-- and test/ is scanned by test/drygate-typography.lua, which holds the patterns and says what
-- counts. drygate.sh finds the files and hands them over in DRYGATE_SOURCES, one path per
-- line, since finding files is the shell's half of the split. A line carrying a type-exempt
-- declaration with a reason, an icon drawn into a small canvas, is not a finding, it is
-- counted as accepted and still printed, so an exemption is never silent. Run without the
-- variable, this check has nothing to read and says so as a warning rather than passing
-- quietly.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-typography.lua")
  local list = os.getenv("DRYGATE_SOURCES")
  if not list or list == "" then
    warning("dry gate did not run the typography check, DRYGATE_SOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      local found = scanner.scanFile(path)
      if not found then
        warning(string.format("dry gate could not read '%s' for the typography check", rel))
      else
        for _, hit in ipairs(found) do
          if hit.exempt then
            accepted[#accepted + 1] = string.format("accepted, %s:%d, type-exempt, %s", rel, hit.line, hit.exempt)
          else
            findings[#findings + 1] = string.format(
              "dry gate refused '%s', line %d, %s outside lib/ui, '%s', move it onto a kit role or a radius derived from the surface, or if it is an icon drawn into a canvas declare it with a type-exempt comment and a reason",
              rel, hit.line, hit.what, hit.source)
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Six, the icon drawing rule. Olm draws every row icon, so a file under plugins that creates a
-- canvas and snapshots it with imageFromCanvas is a plugin drawing an icon of its own, see
-- test/drygate-drawing.lua. It reads the same DRYGATE_SOURCES list as the typography check,
-- restricted to plugins. A file that genuinely has to draw, content such as a thumbnail or a
-- glyph the engine cannot express, is declared in test/drygate-accepted.txt with its reason,
-- where this gate's other exemptions live, and goes through finding() like every other line.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-drawing.lua")
  local list = os.getenv("DRYGATE_SOURCES")
  if list and list ~= "" then
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if rel:sub(1, 8) == "plugins/" then
        local line = scanner.scanFile(path)
        if line then
          finding(string.format(
            "dry gate refused '%s', it draws onto a canvas to produce an image, a plugin never draws a row icon, declare it under icons in the manifest and name it on the row, or if it is content or a drawing the icon engine cannot express list the file in test/drygate-accepted.txt with a reason",
            rel))
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Seven, the icon declarations, see test/drygate-icons.lua. Two questions are asked here.
--
-- The first is static. A row literal icon = "key" in a plugin's own Lua must name a key its
-- manifest declares under icons, since a key nothing declares draws nothing and the plugin only
-- says so at run time. Every Lua file under a plugin or a host directory is read, the manifest
-- included, so defaults.icon and a binding's icon are held to the same rule.
--
-- The second is a report. For every icon source, one line says how many declared specs have an
-- entry for it, and a warning names each plugin and key that has none, so a set that does not
-- cover everything is visible rather than found by a row that draws nothing. A spec marked
-- content = true is left out of the counts. Content built at run time, an emoji picker's glyph
-- or a country flag, is not in a manifest and so is not counted at all.
----------------------------------------------------------------------------------------

do
  local iconsScan = dofile(scriptDir .. "drygate-icons.lua")
  local list = os.getenv("DRYGATE_SOURCES")
  local paths = {}
  if list and list ~= "" then
    for path in list:gmatch("[^\n]+") do paths[#paths + 1] = path end
  end

  for _, path in ipairs(paths) do
    local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
    local dir = rel:match("^plugins/([^/]+)/") or rel:match("^host/([^/]+)/")
    local manifest = dir and manifestsByDir[dir]
    if manifest then
      local f = io.open(path, "r")
      if f then
        local text = f:read("a")
        f:close()
        local declaredKeys = type(manifest.icons) == "table" and manifest.icons or {}
        for _, hit in ipairs(iconsScan.literalKeys(text)) do
          if declaredKeys[hit.key] == nil then
            finding(string.format(
              "dry gate refused '%s', line %d, icon = \"%s\" names a key the manifest of '%s' does not declare under icons, declare it there with an emoji and an sf entry or name one it has",
              rel, hit.line, hit.key, dir))
          end
        end
      end
    end
  end

  -- The third is the marker rule, lib/registrar.lua's own validateMarkers, the check a plugin
  -- meets at register, so the gate and the load refuse the same thing. A row in a pick one list
  -- says chosen and Olm draws its own radio pair, so a plugin's manifest declaring a marker is a
  -- second one. The actions pane is a host and owns the pairs, so only plugins are read. Beside it,
  -- a marker emoji or sf symbol written straight into a plugin's code as a row's table spec, which
  -- no manifest check can see.
  for _, path in ipairs(paths) do
    local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
    local dir = rel:match("^plugins/([^/]+)/")
    local manifest = dir and manifestsByDir[dir]
    if manifest and rel == "plugins/" .. dir .. "/manifest.lua" then
      registrarLib.validateMarkers(rel, manifest, { log = function(_, message)
        finding((message:gsub("^registrar refused", "dry gate refused")))
      end })
    elseif dir and rel:match("%.lua$") and not rel:match("/test/") then
      local f = io.open(path, "r")
      if f then
        local text = f:read("a")
        f:close()
        for _, hit in ipairs(iconsScan.literalEmoji(text)) do
          if registrarLib.isMarkerEmoji(hit.emoji) then
            finding(string.format(
              "dry gate refused '%s', line %d, emoji = \"%s\" draws a selection marker, a row says chosen = true or false and Olm draws its own radio pair, 🔘 and ⚪, see lib/icons/rows.lua",
              rel, hit.line, hit.emoji))
          end
        end
        for _, hit in ipairs(iconsScan.literalSf(text)) do
          if registrarLib.MARKER_SF[hit.sf] then
            finding(string.format(
              "dry gate refused '%s', line %d, sf = \"%s\" draws a selection marker, a row says chosen = true or false or on = true or false and Olm draws its own pairs, see lib/icons/rows.lua",
              rel, hit.line, hit.sf))
          end
        end
      end
    end
  end

  local declared = {}
  local dirs = {}
  for dir in pairs(manifestsByDir) do dirs[#dirs + 1] = dir end
  table.sort(dirs)
  for _, dir in ipairs(dirs) do
    local manifest = manifestsByDir[dir]
    -- The registrar's own check of the icons table and of defaults.icon, so a key the manifest
    -- names as its identity icon without declaring it is a finding here and not only a refused
    -- registration at load.
    registrarLib.validateIcons(identityOfDir[dir] or dir, manifest, {
      log = function(_, message) finding("dry gate, " .. message) end,
    })
    if type(manifest.icons) == "table" then
      for key, spec in pairs(manifest.icons) do
        if type(spec) == "table" then declared[#declared + 1] = { owner = dir, key = key, spec = spec } end
      end
    end
    local identity = type(manifest.defaults) == "table" and manifest.defaults.icon
    if type(identity) == "table" then
      declared[#declared + 1] = { owner = dir, key = "defaults.icon", spec = identity }
    end
  end

  local sources = iconsScan.sourceNames(paths)
  if #sources > 0 then
    local report = iconsScan.coverage(declared, sources)
    for _, source in ipairs(sources) do
      coverageLines[#coverageLines + 1] = string.format(
        "icon coverage, %s has an entry for %d of %d declared specs%s",
        source, report.covered[source], report.total,
        report.content > 0 and string.format(", %d content spec(s) not counted", report.content) or "")
      for _, item in ipairs(report.missing[source]) do
        warning(string.format("icon coverage, '%s' has no %s entry", item, source))
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Seven and a half, the key cap rule. Every chip a key stands on is filled by one function,
-- keycapColor in lib/ui/style.lua, which the bottom bar, its floating panes, the glass bar and the
-- kit's badge all call, so a change to how a key looks reaches every one of them. A file that
-- reads the keycap alpha itself is computing a chip on its own and can drift, the way the cheat
-- sheet's badge once filled with the highlight while every other chip did not. DRYGATE_SOURCES
-- already leaves lib/ui out, which is where the rule lives.
----------------------------------------------------------------------------------------

do
  local list = os.getenv("DRYGATE_SOURCES")
  for path in (list or ""):gmatch("[^\n]+") do
    local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
    local f = io.open(path, "r")
    if f then
      local n = 0
      for line in f:lines() do
        n = n + 1
        if not line:match("^%s*%-%-") and (line:find("alpha%.keycap") or line:find("alpha%[%s*[\"']keycap")) then
          finding(string.format(
            "dry gate refused '%s', line %d, reads the keycap alpha itself, a key chip is filled by ui.keycapColor so every chip follows one rule, see lib/ui/style.lua",
            rel, n))
        end
      end
      f:close()
    end
  end
end

----------------------------------------------------------------------------------------
-- Eight, the layer rule, see test/drygate-leaks.lua. No file outside plugins/ names a plugin
-- identity in code or data, the person's config, tests and docs excepted, which
-- drygate.sh leaves out of DRYGATE_LEAKSOURCES. Identities are read from the manifests this
-- run already loaded, never listed here.
--
-- FAILING since the core split finished. Each hit is a finding and fails the gate. A
-- deliberate exception is declared once, in test/drygate-accepted.txt, as the exact finding
-- line with a reason. Setting LEAK_FAILS back to false prints each hit as a leak warning that
-- fails nothing, which is report mode, and in report mode no accepted line can match, since a
-- warning cannot be accepted, so every leak line there is reported as stale.
----------------------------------------------------------------------------------------

do
  local LEAK_FAILS = true
  local leaksScan = dofile(scriptDir .. "drygate-leaks.lua")
  local identities, dirs = {}, {}
  -- Only a manifest under plugins/ is a plugin, a host is core and core may name core.
  for dir, identity in pairs(identityOfDir) do
    if pathOfDir[dir] and pathOfDir[dir]:find("/plugins/", 1, true) then
      identities[identity] = true
      dirs[dir] = true
    end
  end
  local list = os.getenv("DRYGATE_LEAKSOURCES")
  if list and list ~= "" then
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      local f = io.open(path, "r")
      if f then
        local text = f:read("a")
        f:close()
        -- Hits are counted per line text, identity and form, and both the line and the count are
        -- part of the finding text, so an accepted entry accepts exactly that many on exactly
        -- that line. A further hit on an accepted line changes the count, the old entry then
        -- matches nothing and the new text is a finding of its own, which is how a third "emoji"
        -- on one line cannot ride along. The line is named by its text rather than its number,
        -- so an accepted entry survives an edit elsewhere in the file and goes stale only when
        -- its own line changes.
        local counts, order = {}, {}
        for _, hit in ipairs(leaksScan.scan(text, identities, dirs)) do
          local key = table.concat({ hit.text, hit.identity, hit.form }, "\0")
          if not counts[key] then counts[key] = { hit = hit, n = 0 }; order[#order + 1] = key end
          counts[key].n = counts[key].n + 1
        end
        for _, key in ipairs(order) do
          local hit, n = counts[key].hit, counts[key].n
          local line = string.format(
            "dry gate refused '%s', %d hit(s) on the line `%s`, names the plugin '%s' as %s, only plugins/ and the person's config may name a plugin, go through a manifest declaration or a contract instead, or list the exact line in test/drygate-accepted.txt with a reason, the count is part of the line so an accepted entry accepts exactly that many hits",
            rel, n, hit.text, hit.identity, hit.form)
          if LEAK_FAILS then finding(line) else warning("layer leak, " .. line) end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Nine, the rename proof, see test/drygate-rename.lua. drygate.sh runs it before this file and
-- hands over its output in DRYGATE_RENAMEPROOF. A line saying core decided differently once the
-- plugins were renamed, or that a scrambled name never reached core, is a finding and is never
-- accepted, since the fix for one is in core. A weak proof, the root raising under the stub, is
-- a warning, and so is a proof that did not run at all. Its count line prints beside the icon
-- coverage lines.
----------------------------------------------------------------------------------------

do
  local path = os.getenv("DRYGATE_RENAMEPROOF")
  local f = path and io.open(path, "r")
  if not f then
    warning("dry gate did not run the rename proof, DRYGATE_RENAMEPROOF names no output, run it through test/drygate.sh beside a person's init.lua")
  else
    local summary
    for line in f:lines() do
      if line:match("^rename proof, ") then
        summary = line
      elseif line:match("^dry gate refused ") then
        findings[#findings + 1] = line
      elseif line:match("^dry gate, ") then
        warning(line:sub(#"dry gate, " + 1))
      elseif line ~= "" then
        findings[#findings + 1] = "dry gate refused the rename proof, it printed a line it never prints, " .. line
      end
    end
    f:close()
    if summary then
      coverageLines[#coverageLines + 1] = summary
    else
      findings[#findings + 1] = "dry gate refused the rename proof, it ended without its count line, so it did not finish"
    end
  end
end

----------------------------------------------------------------------------------------
-- Ten, the search rule, see test/drygate-search.lua, which states every shape it hits and the
-- ones a static scan cannot see. Every list is searched by the shared matcher and ranked by
-- lib/chooser/rank.lua, docs/PLAN-UNIFIED-SEARCH.md phase four, so outside lib/chooser, lib/ui
-- and the test directories a false or named matcher, a call of a matcher or of a local aliasing
-- one, the engine outside the three hosts that rank for a list, a find of the typed text
-- deciding a row and a sort by a query or a match score are findings, each naming its file and
-- line. A line carrying a search-exempt comment with a comma and a reason, a field that is input
-- or a confirm, is counted as accepted and still printed, the way a type-exempt line is, so an
-- exemption is never silent.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-search.lua")
  local list = os.getenv("DRYGATE_SOURCES")
  if not list or list == "" then
    warning("dry gate did not run the search check, DRYGATE_SOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if scanner.applies(rel) then
        local found = scanner.scanFile(path, rel)
        if not found then
          warning(string.format("dry gate could not read '%s' for the search check", rel))
        else
          for _, hit in ipairs(found) do
            if hit.exempt then
              accepted[#accepted + 1] = string.format("accepted, %s:%d, search-exempt, %s", rel, hit.line, hit.exempt)
            else
              findings[#findings + 1] = string.format(
                "dry gate refused '%s', line %d, %s, '%s', let the shared search rank the rows, declare pinned, fromQuery, tier or bonus on them, or if the field is not a search say so with a search-exempt comment and a reason",
                rel, hit.line, hit.what, hit.source)
            end
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Eleven, the binding rule, see test/drygate-binding.lua, which states the three shapes and
-- what a static scan cannot see. Olm binds every key from the keymap, so under plugins/ and
-- host/ a call of hs.hotkey.bind, of hs.hotkey.new or of any bind function is a finding naming
-- its file and line. There is no exemption comment, since no plugin and no host has a reason
-- to bind a key of its own, and a genuine exception would go in test/drygate-accepted.txt.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-binding.lua")
  local list = os.getenv("DRYGATE_SOURCES")
  if not list or list == "" then
    warning("dry gate did not run the binding check, DRYGATE_SOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if scanner.applies(rel) then
        local found = scanner.scanFile(path)
        if not found then
          warning(string.format("dry gate could not read '%s' for the binding check", rel))
        else
          for _, hit in ipairs(found) do
            finding(string.format(
              "dry gate refused '%s', line %d, %s, '%s', declare the action under provides.actions and suggest its key in defaults.bindings, Olm binds every key",
              rel, hit.line, hit.what, hit.source))
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- The key vocabulary rule, see test/drygate-kbd.lua. Every key a person reads is a constant of
-- lib/kbd.lua and a chord is a list of them, so a key glyph written in any other Lua or Swift file
-- of the spoon is a finding naming its line, unless the line declares kbd-exempt and a reason,
-- which is counted as accepted and still printed.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-kbd.lua")
  local list = (os.getenv("DRYGATE_SOURCES") or "") .. "\n" .. (os.getenv("DRYGATE_SWIFTSOURCES") or "")
  if not list:find("%S") then
    warning("dry gate did not run the key vocabulary check, DRYGATE_SOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if scanner.applies(rel) then
        local found = scanner.scanFile(path)
        if not found then
          warning(string.format("dry gate could not read '%s' for the key vocabulary check", rel))
        else
          for _, hit in ipairs(found) do
            if hit.exempt then
              accepted[#accepted + 1] = string.format("accepted, %s:%d, kbd-exempt, %s", rel, hit.line, hit.exempt)
            else
              findings[#findings + 1] = string.format(
                "dry gate refused '%s', line %d, %s outside lib/kbd.lua, '%s', name the key by its kbd constant and spell a chord through kbd, or declare it with a kbd-exempt comment and a reason",
                rel, hit.line, hit.what, hit.source)
            end
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- The one motion rule, see test/drygate-motion.lua. Every surface the swift library draws comes
-- and goes through native/Motion.swift, so a window ordered, faded or animated in any other source of
-- that library is a finding naming its line, unless the line declares motion-exempt and a
-- reason, counted as accepted and printed.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-motion.lua")
  local list = os.getenv("DRYGATE_SWIFTSOURCES") or ""
  if not list:find("%S") then
    warning("dry gate did not run the motion check, DRYGATE_SWIFTSOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if scanner.applies(rel) then
        local found = scanner.scanFile(path)
        if not found then
          warning(string.format("dry gate could not read '%s' for the motion check", rel))
        else
          for _, hit in ipairs(found) do
            if hit.exempt then
              accepted[#accepted + 1] = string.format("accepted, %s:%d, motion-exempt, %s", rel, hit.line, hit.exempt)
            else
              findings[#findings + 1] = string.format(
                "dry gate refused '%s', line %d, %s outside native/Motion.swift, '%s', show and hide it through Motion.appear and Motion.disappear or a WindowMotion, or declare it with a motion-exempt comment and a reason",
                rel, hit.line, hit.what, hit.source)
            end
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- The surface rule, see test/drygate-surfaces.lua. A plugin says what is shown and the core shows
-- it, so a plugin file that puts an alert, a dialog, a webview, a drawing, a chooser, a shown canvas
-- or a native window on screen itself is a finding naming its line, unless the line declares
-- surface-exempt and a reason, counted as accepted and printed.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-surfaces.lua")
  local list = (os.getenv("DRYGATE_SOURCES") or "") .. "\n" .. (os.getenv("DRYGATE_SWIFTSOURCES") or "")
  for path in list:gmatch("[^\n]+") do
    local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
    if scanner.applies(rel) then
      local found = scanner.scanFile(path)
      if not found then
        warning(string.format("dry gate could not read '%s' for the surface check", rel))
      else
        for _, hit in ipairs(found) do
          if hit.exempt then
            accepted[#accepted + 1] = string.format("accepted, %s:%d, surface-exempt, %s", rel, hit.line, hit.exempt)
          else
            findings[#findings + 1] = string.format(
              "dry gate refused '%s', line %d, %s put on screen by a plugin, '%s', hand it to the core instead, a message through the notify word, a preview through the preview pane, rows through the stage, or declare it with a surface-exempt comment and a reason",
              rel, hit.line, hit.what, hit.source)
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- The Swift look rule, see test/drygate-swiftlook.lua. Every icon and font follows one global set,
-- so a Swift line in Olm.app or the swift chooser that builds a font, writes a colour or picks a
-- symbol weight by hand is a finding naming its line, unless the line declares look-exempt and a
-- reason, counted as accepted and printed.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-swiftlook.lua")
  local list = os.getenv("DRYGATE_SWIFTSOURCES") or ""
  if not list:find("%S") then
    warning("dry gate did not run the Swift look check, DRYGATE_SWIFTSOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if scanner.applies(rel) then
        local found = scanner.scanFile(path)
        if not found then
          warning(string.format("dry gate could not read '%s' for the Swift look check", rel))
        else
          for _, hit in ipairs(found) do
            if hit.exempt then
              accepted[#accepted + 1] = string.format("accepted, %s:%d, look-exempt, %s", rel, hit.line, hit.exempt)
            else
              findings[#findings + 1] = string.format(
                "dry gate refused '%s', line %d, %s, '%s', read it from the look, the Style the bridge hands over, or declare it with a look-exempt comment and a reason",
                rel, hit.line, hit.what, hit.source)
            end
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- The actions rule between a plugin's two halves, see test/drygate-actions.lua. Every action a Lua
-- plugin's list names, under the method name a key sends, is declared by its Swift twin's manifest
-- or answered by the stage, so no key or actions pane row is dropped in the app in silence.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-actions.lua")
  local list = os.getenv("DRYGATE_SWIFTSOURCES") or ""
  local paths = {}
  for path in list:gmatch("[^\n]+") do paths[#paths + 1] = path end
  local compose = io.open(spoonDir .. "root/compose.lua", "r")
  local stage = io.open(spoonDir .. "app/Sources/OlmCore/Stage.swift", "r")
  if #paths == 0 or not compose or not stage then
    warning("dry gate did not run the actions check, it needs DRYGATE_SWIFTSOURCES, root/compose.lua and Stage.swift")
  else
    local map = scanner.methodMap(compose:read("a"))
    local verbs = scanner.stageVerbs(stage:read("a"))
    local manifests = {}
    for dir, value in pairs(manifestsByDir) do manifests[dir] = { identity = identityOfDir[dir], manifest = value } end
    for _, hit in ipairs(scanner.check(manifests, scanner.swiftTwins(paths), map, verbs)) do
      findings[#findings + 1] = string.format(
        "dry gate refused '%s', its list's action %s reaches Olm.app as %s, which app/Plugins/%s declares no action for and the stage does not answer, declare Action(id: \"%s\") there",
        hit.plugin, hit.action, hit.method, hit.swift, hit.method)
    end
  end
  if compose then compose:close() end
  if stage then stage:close() end
end

----------------------------------------------------------------------------------------
-- The glyph icon rule, see test/drygate-glyph.lua. Only a list declared there draws glyph icons, so
-- a Swift file elsewhere naming Icon.glyph or building a Glyph is a finding naming its line.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-glyph.lua")
  local list = os.getenv("DRYGATE_SWIFTSOURCES") or ""
  if not list:find("%S") then
    warning("dry gate did not run the glyph icon check, DRYGATE_SWIFTSOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if scanner.applies(rel) then
        local found = scanner.scanFile(path)
        if not found then
          warning(string.format("dry gate could not read '%s' for the glyph icon check", rel))
        else
          for _, hit in ipairs(found) do
            findings[#findings + 1] = string.format(
              "dry gate refused '%s', line %d, a glyph icon in a list that does not declare them, '%s', draw a symbol or an emoji, or declare the list in test/drygate-glyph.lua with its reason",
              rel, hit.line, hit.source)
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- The names rule, see test/drygate-names.lua. Every part a person sees has one name, so a word
-- retired on 2026-11-02 in any Lua, Swift or Markdown file of the spoon is a finding naming its
-- line, unless the line declares names-exempt and a reason, counted as accepted and printed.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-names.lua")
  local list = os.getenv("DRYGATE_NAMESOURCES") or ""
  if not list:find("%S") then
    warning("dry gate did not run the names check, DRYGATE_NAMESOURCES names no files, run it through test/drygate.sh")
  else
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      if scanner.applies(rel) then
        local found = scanner.scanFile(path)
        if not found then
          warning(string.format("dry gate could not read '%s' for the names check", rel))
        else
          for _, hit in ipairs(found) do
            if hit.exempt then
              accepted[#accepted + 1] = string.format("accepted, %s:%d, names-exempt, %s", rel, hit.line, hit.exempt)
            else
              findings[#findings + 1] = string.format(
                "dry gate refused '%s', line %d, %s, '%s', see the Names section of AGENTS.md, or declare it with a names-exempt comment and a reason",
                rel, hit.line, hit.what, hit.source)
            end
          end
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Twelve, no key in lib/surface.lua, see test/drygate-binding.lua's keyLiterals. The keys a
-- list's shared verbs sit on are Olm's own all layer and the person's lists section since phase 7
-- of the keymap plan, so a key literal written back into the builder is a finding naming its
-- line. Read straight from the spoon, since the rule names one file. A quoted string is set aside
-- first, so a log message is not a field. It cannot see a key reached through a local, or a value
-- that starts on the line after key =, and a review reads for those.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-binding.lua")
  local rels = {}
  for rel in pairs(scanner.keyLiteralFiles) do rels[#rels + 1] = rel end
  table.sort(rels)
  for _, rel in ipairs(rels) do
    local f = io.open(spoonDir .. rel, "r")
    if not f then
      warning(string.format("dry gate could not read '%s' for the key literal check", rel))
    else
      local text = f:read("a")
      f:close()
      for _, hit in ipairs(scanner.keyLiterals(text)) do
        finding(string.format(
          "dry gate refused '%s', line %d, %s, '%s', a shared list verb's key is Olm's all layer in lib/keymap.lua and a person moves it in the lists section of keymap.toml",
          rel, hit.line, hit.what, hit.source))
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Thirteen, no JavaScript in Hammerspoon's process, see test/drygate-jxa.lua. Every call of
-- hs.osascript.javascript leaks a JavaScriptCore context group, so a call anywhere in the spoon
-- is a finding naming its line. JavaScript that has to run goes through osascript in its own
-- process, as the SF Symbol source does.
----------------------------------------------------------------------------------------

do
  local scanner = dofile(scriptDir .. "drygate-jxa.lua")
  local list = os.getenv("DRYGATE_SOURCES")
  if list and list ~= "" then
    for path in list:gmatch("[^\n]+") do
      local rel = path:sub(1, #spoonDir) == spoonDir and path:sub(#spoonDir + 1) or path
      local f = io.open(path, "r")
      if f then
        local text = f:read("a")
        f:close()
        for _, hit in ipairs(scanner.scan(text)) do
          finding(string.format(
            "dry gate refused '%s', line %d, in process JavaScript, '%s', each call leaks a JavaScriptCore context in Hammerspoon, run osascript in its own process through hs.task or read the answer without JavaScript",
            rel, hit.line, hit.source))
        end
      end
    end
  end
end

----------------------------------------------------------------------------------------
-- Fourteen, a launcher row's subtitle fits on one line. The subtitle a person reads is the
-- category, the detail, the chord and the aliases joined, so it is read where it is already
-- spelled whole, the launcher golden, which the goldens check below holds to the real root.
-- SUBTITLE_MAX characters of the caption role fit the narrowest row with its shortcut column,
-- measured on 2026-11-03 at about 354 points, where a longer one ends in an ellipsis. A detail
-- is a short phrase for that reason, see the subtitle rule in docs/PLUGIN-AUTHORING.md.
----------------------------------------------------------------------------------------

do
  local SUBTITLE_MAX = 50
  local f = io.open(scriptDir .. "launcher.golden", "r")
  if f then
    for line in f:lines() do
      local id, _, subtitle = line:match("^[^\t]*\t([^\t]*)\t([^\t]*)\t([^\t]*)")
      local n = subtitle and utf8.len(subtitle)
      if n and n > SUBTITLE_MAX then
        finding(string.format(
          "dry gate refused launcher row '%s', its subtitle '%s' is %d characters, more than %d fit on one row, shorten its detail",
          id, subtitle, n, SUBTITLE_MAX))
      end
    end
    f:close()
  end
end

----------------------------------------------------------------------------------------
-- An accepted line that no longer matches anything this run is itself a finding, appended
-- straight to the real list rather than through finding() above, so it is never itself
-- eligible to be accepted away, the one rule that keeps this file from rotting.
----------------------------------------------------------------------------------------

do
  local staleText = {}
  for text in pairs(acceptedReason) do
    if not acceptedSeen[text] then staleText[#staleText + 1] = text end
  end
  table.sort(staleText)
  for _, text in ipairs(staleText) do
    findings[#findings + 1] = string.format(
      "dry gate refused test/drygate-accepted.txt, its line '%s' does not match any finding this run, remove it or reverify and reword it",
      text)
  end
end

----------------------------------------------------------------------------------------
-- Output. One line per finding, then accepted findings, then warnings, then unknowns, then
-- a summary. Zero output noise on a clean tree means zero findings and zero warnings; an
-- accepted finding still prints, since accepting one is never silent, and an unknown still
-- prints, since silence about a module this gate could not verify would be the false green
-- the whole design of this file exists to refuse. Neither an accepted finding nor a plain
-- unknown fails the gate; a clean tree, meaning every finding is either genuinely absent or
-- explicitly accepted, exits zero, loudly checkable, rather than nonzero forever, which is
-- what a real regression on a genuinely clean tree needs to mean something.
----------------------------------------------------------------------------------------

table.sort(findings)
table.sort(accepted)
table.sort(warnings)
table.sort(unknowns)

for _, line in ipairs(findings) do print(line) end
for _, line in ipairs(accepted) do print(line) end
for _, line in ipairs(warnings) do print("warning, " .. line) end
for _, line in ipairs(unknowns) do print(line) end
for _, line in ipairs(coverageLines) do print(line) end

local pluginCount = 0
for _ in pairs(manifestsByDir) do pluginCount = pluginCount + 1 end

print(string.format(
  "olm dry gate, %d plugin(s) checked, %d finding(s), %d accepted, %d warning(s), %d unknown%s",
  pluginCount, #findings, #accepted, #warnings, #unknowns, strict and ", strict" or ""))

local failed = (#findings > 0) or (strict and #unknowns > 0)
os.exit(failed and 1 or 0)
