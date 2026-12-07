-- Records test/fixtures/processes/model.json from plugins/processes/model.lua, the Processes plugin's
-- pure half, docs/DESIGN-APP-PROCESSES.md. Each case is plain values in and what the Lua answered out,
-- wrapped as { value } or { none = true } so an answer of nothing is recorded too. Every pid, path,
-- user and container is invented. Rerun after a change made on purpose, and read every changed case.
--
-- "$OLM_LUA" test/processes-record.lua

local here = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local M = assert(loadfile(here .. "../plugins/processes/model.lua"))()
local calls = assert(loadfile(here .. "processes-calls.lua"))()

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

-- The model is answered over a copy, since the merge titles the rows it is handed and the case must
-- record the input as it was given.
local cases = {}
local function add(kind, name, input)
  cases[#cases + 1] = { kind = kind, name = name, input = copy(input), expect = calls.answer(M, kind, copy(input)) }
end

local HOME = "/Users/sam"
local NOW = 1790000000
local OPTS = {
  runtimes = { "node", "Python3", "ruby", "beam.smp" },
  ignoreCommands = { "com.docker.backend", "Code Helper" },
  devRoots = { "Development", "Projects" },
  genericDirs = { "static", "src", "App" },
  scanTimeoutSeconds = 4,
  stop = { graceSeconds = 2, confirmAbove = 3 },
}

add("constants", "the sizes, the calls, the defaults and the icon tables", {})

for _, s in ipairs({ "05", "01:05", "02:01:05", "3-02:01:05", "  12:30  ", "bad" }) do
  add("etimeSeconds", "'" .. s .. "'", { s = s })
end
add("etimeSeconds", "nothing", {})
for _, n in ipairs({ 0, 59, 60, 3599, 3600, 86399, 86400, 200000 }) do add("humanDuration", n .. " seconds", { seconds = n }) end
for _, kb in ipairs({ 0, 1023, 1024, 1536, 1048575, 1048576, 3221225 }) do add("humanBytes", kb .. " KB", { kb = kb }) end
add("humanBytes", "nothing", {})
for _, p in ipairs({ "/a/b/c", "/a/b/c/", "c", "/", "" }) do
  add("basename", "'" .. p .. "'", { path = p })
  add("dirname", "'" .. p .. "'", { path = p })
end
add("elide", "whitespace folded", { s = "  node\t  server.js\n --port 3000 ", max = 120 })
add("elide", "cut", { s = "abcdefghij", max = 5 })
add("elide", "no max", { s = "a  b" })
add("elide", "nothing", { max = 5 })

-- A process table: a dev server's five deep chain, a portless watcher, a second listener in the dev
-- server's group, an ignored helper, launchd and a stray line.
local PROCS = table.concat({
  "    1     0     1  9000 30-00:00:00 /sbin/launchd",
  "  501     1   501  2100   02:00:00 /bin/zsh -c npm run dev",
  "  502   501   501  4100   01:59:58 npm run dev",
  "  503   502   501  8100   01:59:57 node /Users/sam/Development/shop/node_modules/.bin/next dev",
  "  504   503   501 90100   01:59:50 next-server (v16.2.1)",
  "  505   504   501 30100      10:00 node /Users/sam/Development/shop/node_modules/next/dist/compiled/worker.js",
  "  506   503   501 20100      09:00 node   inspect   --port   9229",
  "  700     1   700 12000   03:00:00 node /Users/sam/Development/tools/node_modules/.bin/tsc --watch",
  "  701   700   700  6000   02:59:00 node /Users/sam/Development/tools/node_modules/typescript/lib/tsserver.js",
  "  800     1   800  5000 1-00:00:00 /Applications/Code Helper.app/x",
  "  900     1   900  7000      00:30 python3 -m http.server 8080",
  "  950     1   950  7000      00:30 python3 /Users/sam/Projects/blog/static/serve.py",
  "this line is not a process",
}, "\n")
add("parseProcs", "a table with groups and a stray line", { out = PROCS })
add("parseProcs", "nothing", { out = "" })
add("orderGroup", "a five deep chain with a sibling", { out = PROCS, pgid = 501, max = 30 })
add("orderGroup", "two roots", { out = "  10 1 10 1 00:01 a\n  11 1 10 1 00:01 b\n  12 10 10 1 00:01 c", pgid = 10, max = 120 })

add("policy", "lowered, under home", { opts = OPTS, home = HOME })
add("policy", "nothing given", { home = HOME })
add("unconfigured", "ports with only a dev root", { source = "ports", opts = { devRoots = { "x" } }, home = HOME })
add("unconfigured", "ports with neither", { source = "ports", opts = {}, home = HOME })
add("unconfigured", "runtimes with no runtimes", { source = "runtimes", opts = { devRoots = { "x" } }, home = HOME })
add("unconfigured", "runtimes with no dev roots", { source = "runtimes", opts = { runtimes = { "node" } }, home = HOME })
add("unconfigured", "runtimes configured", { source = "runtimes", opts = OPTS, home = HOME })
add("unconfigured", "docker never", { source = "docker", opts = {}, home = HOME })
add("ignored", "a prefix, any case", { opts = OPTS, home = HOME, command = "code helper (Renderer)" })
add("ignored", "not a prefix", { opts = OPTS, home = HOME, command = "node" })
add("underDevRoot", "under", { opts = OPTS, home = HOME, cwd = "/Users/sam/Projects/blog" })
add("underDevRoot", "outside", { opts = OPTS, home = HOME, cwd = "/tmp" })
add("underDevRoot", "nothing", { opts = OPTS, home = HOME })

add("listenArgs", "for a user", { user = "sam" })
add("listenArgs", "no user", { user = "" })
add("cwdArgs", "three pids", { pids = { 503, 504, 900 } })
add("namesArgs", "for a user", { user = "sam" })
add("namesArgs", "no user", {})

local LISTEN = table.concat({
  "p504", "cnext-server", "f21", "n*:3000", "f22", "n[::1]:3000", "f23", "n127.0.0.1:3001",
  "p506", "cnode", "n127.0.0.1:9229",
  "p800", "cCode Helper", "n*:5555",
  "p900", "cPython3", "n*:8080",
  "p960", "cruby", "n*:4000",
  "p970", "cdaemon", "n*:7000",
  "x", "nnot after a pid",
}, "\n")
add("parseListeners", "ports once each, a pid with none later", { out = LISTEN })
local CWDS = table.concat({
  "p503", "fcwd", "n/Users/sam/Development/shop",
  "p504", "fcwd", "n/Users/sam/Development/shop",
  "p506", "fcwd", "n/Users/sam/Development/shop",
  "p700", "fcwd", "n/Users/sam/Development/tools",
  "p701", "fcwd", "n/Users/sam/Development/tools",
  "p900", "fcwd", "n/tmp",
  "p950", "fcwd", "n/Users/sam/Projects/blog/static",
  "p970", "fcwd", "n/Users/sam/Projects/odd",
}, "\n")
add("parseCwds", "a cwd per pid", { out = CWDS })
local NAMES = "  503 node\n  504 node\n  505 node\n  700 node\n  701 node\n  800 Code Helper (R\n  950 Python3\n  999 \n"
add("parseNames", "padded, a name with a space, an empty one", { out = NAMES })

add("publishedPorts", "v4 and v6, a range and an unpublished port", {
  field = "0.0.0.0:8000->8000/tcp, [::]:8000->8000/tcp, 127.0.0.1:5433->5432/tcp, 9000/tcp" })
add("publishedPorts", "nothing", { field = "" })

local PROCS_PORTS = PROCS .. "\n  970     1   970  3000   00:05 daemon --serve\n  960     1   960  3000   00:05 ruby app.rb"
add("portScan", "a runtime, a dev root, an ignored one, a process gone and one qualifying on neither", {
  listenOut = LISTEN, procsOut = PROCS_PORTS, cwdOut = CWDS, opts = OPTS, home = HOME, now = NOW })
add("portScan", "everything ignored", { listenOut = "p800\ncCode Helper\nn*:5555", procsOut = PROCS, cwdOut = "",
  opts = OPTS, home = HOME, now = NOW })
add("runtimeScan", "a group's shallowest member under a dev root stands for it", {
  namesOut = NAMES, procsOut = PROCS, cwdOut = CWDS, opts = OPTS, home = HOME, now = NOW })
add("runtimeScan", "nothing on the list", { namesOut = "  1 launchd", procsOut = PROCS, cwdOut = "", opts = OPTS,
  home = HOME, now = NOW })

local DOCKER = table.concat({
  "a1b2c3d4e5f6|shop-web-1|shop-web|0.0.0.0:8000->8000/tcp, [::]:8000->8000/tcp|Up 2 hours",
  "f6e5d4c3b2a1|shop-db-1|postgres:16|5432/tcp|Up 2 hours (healthy)",
  "|nameless|x||Up",
  "not a container line",
}, "\n")
add("containerRows", "two containers, a nameless id and a stray line", { out = DOCKER })

add("label", "its own title", { row = { title = "shop-web-1", cwd = "/a/b" }, genericDirs = {} })
add("label", "a cwd", { row = { cwd = "/Users/sam/Development/shop" }, genericDirs = { "static" } })
add("label", "a generic cwd walks up", { row = { cwd = "/Users/sam/Projects/blog/static" }, genericDirs = { "static" } })
add("label", "a generic cwd at the root", { row = { cwd = "/static" }, genericDirs = { "static" } })
add("label", "runtime and pid", { row = { runtime = "node", pid = 12 }, genericDirs = {} })
add("label", "runtime only", { row = { runtime = "node" }, genericDirs = {} })
add("label", "pid only", { row = { pid = 12 }, genericDirs = {} })

-- The merge: a container claims the proxy's ports, a listener with one claimed port and one free one
-- survives, a second listener in one group survives on its own port, a portless row whose tree was
-- claimed is dropped, and the order is tier, newest, title.
local container = { key = "container:c1", title = "shop-web-1", ports = { 8000 }, tier = 1, startedAt = 0, tree = {} }
local proxy = { key = "pid:40", runtime = "com.docker", pid = 40, ports = { 8000 }, cwd = "/", tier = 0, startedAt = 10,
  tree = { { pid = 40, depth = 0 } } }
local partial = { key = "pid:41", runtime = "node", pid = 41, ports = { 8000, 8001 }, cwd = "/Users/sam/Development/a",
  tier = 0, startedAt = 20, tree = { { pid = 41, depth = 0 } } }
local first = { key = "pid:50", runtime = "node", pid = 50, pgid = 50, ports = { 3000 }, cwd = "/Users/sam/Development/b",
  tier = 0, startedAt = 30, tree = { { pid = 50, depth = 0 }, { pid = 51, depth = 1 } } }
local second = { key = "pid:51", runtime = "node", pid = 51, pgid = 50, ports = { 9229 }, cwd = "/Users/sam/Development/b",
  tier = 0, startedAt = 30, tree = { { pid = 50, depth = 0 }, { pid = 51, depth = 1 } } }
local watcher = { key = "pgid:50", runtime = "node", pid = 51, pgid = 50, ports = {}, cwd = "/Users/sam/Development/b",
  tier = 2, startedAt = 30, tree = { { pid = 50, depth = 0 }, { pid = 51, depth = 1 } } }
local other = { key = "pgid:60", runtime = "node", pid = 60, pgid = 60, ports = {}, cwd = "/Users/sam/Development/c/src",
  tier = 2, startedAt = 5, tree = { { pid = 60, depth = 0 } } }
add("merge", "docker, ports, runtimes", { perSource = { { container }, { proxy, partial, first, second }, { watcher, other } },
  genericDirs = { "src" } })
add("merge", "registration reversed", { perSource = { { proxy }, { container } }, genericDirs = {} })
add("merge", "nothing", { perSource = { {}, {} }, genericDirs = {} })

add("refuseTarget", "a group", { row = { pgid = 50 } })
add("refuseTarget", "launchd", { row = { pid = 1 } })
add("refuseTarget", "nothing", { row = {} })
local PROTECTED = { { pid = 700, name = "Hammerspoon" }, { pid = 950, name = "Olm" } }
add("stopVerdict", "gone", { row = { pgid = 4242 }, procsOut = PROCS, opts = {}, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "launchd in the group", { row = { pgid = 1 }, procsOut = PROCS, opts = {}, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "the asking process in the group", { row = { pgid = 700 }, procsOut = PROCS, opts = {}, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "the second protected name", { row = { pgid = 950 }, procsOut = PROCS, opts = {}, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "larger than the threshold", { row = { pgid = 501 }, procsOut = PROCS, opts = {}, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "larger, confirmed", { row = { pgid = 501 }, procsOut = PROCS, opts = { confirmed = true }, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "forced", { row = { pgid = 501 }, procsOut = PROCS, opts = { force = true, confirmed = true }, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "one process", { row = { pgid = 900 }, procsOut = PROCS, opts = {}, protected = PROTECTED, confirmAbove = 3 })
add("stopVerdict", "a pid with no group", { row = { pid = 900 }, procsOut = PROCS, opts = {}, protected = {}, confirmAbove = 3 })
add("survivors", "two left", { out = "  1 1\n  503 501\n  504 501\n  900 900\n", pgid = 501 })
add("survivors", "none", { out = "  1 1\n", pgid = 501 })
add("survivors", "no group", { out = "  1 1\n", })
for _, step in ipairs({ "killed", "killFailed", "stopFailed", "stopped", "wouldNotDie", "forced", "other" }) do
  add("stopMessage", step, { step = step, label = "5 processes", err = "exit 1 no such process", grace = 3 })
end
local CONTAINER = { containerId = "a1b2c3d4e5f6", containerName = "shop-web-1" }
add("dockerStop", "gracefully", { row = CONTAINER, force = false, grace = 3, timeout = 5 })
add("dockerStop", "forced", { row = CONTAINER, force = true, grace = 3, timeout = 5 })
add("dockerStop", "no container", { row = {}, force = false, grace = 3, timeout = 5 })
add("dockerMessage", "stopped", { row = CONTAINER, force = false })
add("dockerMessage", "killed, by id", { row = { containerId = "a1b2" }, force = true })
add("dockerMessage", "failed", { row = CONTAINER, force = false, err = "timed out" })
add("dockerMessage", "kill failed", { row = CONTAINER, force = true, err = "exit 1" })

for _, s in ipairs({ "0:00.50", "1:02.25", "1:01:02.25", "2-01:01:02.25", "x:1", "" }) do
  add("cpuSeconds", "'" .. s .. "'", { s = s })
end
add("cpuSeconds", "nothing", {})

-- Three samples a second apart over two groups and a lone pid: a member's time going down is ignored,
-- a member leaving takes nothing away, a target the table lacks gets no reading, and the history is
-- capped at two and dropped for a key no longer watched.
local T = { { key = "pid:503", pid = 503, pgid = 501 }, { key = "pgid:700", pid = 700, pgid = 700 },
  { key = "pid:900", pid = 900 }, { key = "pid:4242", pid = 4242, pgid = 4242 } }
add("sample", "three samples", { cfg = { historySamples = 2, cpuWeight = 0.5, memWeight = 0.5, memReferenceMb = 1 }, steps = {
  { at = 100, targets = T, out = "  503 501 1000 0:01.00\n  504 501 2000 0:02.00\n  700 700 500 0:10.00\n  900 900 300 0:00.00\n" },
  { at = 101, targets = T, out = "  503 501 1000 0:01.50\n  504 501 2048 0:02.20\n  700 700 500 0:09.00\n  900 900 300 0:00.00\n" },
  { at = 102.5, targets = { T[1], T[3] }, out = "  503 501 1024 0:02.25\n  900 900 300 0:00.30\n  bad line\n" },
} })
add("sample", "one sample has no cpu", { steps = { { at = 1, targets = T, out = "  503 501 1000 0:01.00\n" } } })
add("score", "defaults", { cpu = 50, rss = 524288 })
add("score", "no cpu", { rss = 1048576 })
add("score", "set weights", { cpu = 100, rss = 0, cfg = { cpuWeight = 1 } })
add("nextDelay", "warming up", { samples = 1 })
add("nextDelay", "settled", { samples = 2 })
add("nextDelay", "set interval", { samples = 5, cfg = { intervalSeconds = 3 } })
add("targets", "rows with and without a pid", { rows = { { key = "a", pid = 1, pgid = 1 }, { key = "b" }, { key = "c", pid = 3 } } })

local NEXT = { runtime = "node", commandFull = "next-server (v16.2.1)", command = "next-server (v16.2.1)",
  cwd = "/Users/sam/Development/shop" }
add("classify", "next by its own title", { row = NEXT })
add("classify", "vite by a path", { row = { runtime = "node", commandFull = "node /x/node_modules/vite/bin/vite.js" } })
add("classify", "invite is not vite", { row = { runtime = "node", commandFull = "node server.js", cwd = "/Users/sam/invite" } })
add("classify", "a label and no icon", { row = { runtime = "python3", commandFull = "gunicorn app:app" } })
add("classify", "nothing to read", { row = { runtime = "node" } })
add("iconFor", "next", { row = NEXT })
add("iconFor", "a runtime's own icon", { row = { runtime = "Python3", commandFull = "python3 serve.py" } })
add("iconFor", "a label keeps the runtime's icon", { row = { runtime = "ruby", commandFull = "bundle exec puma" } })
add("iconFor", "a container stays a whale", { row = { runtime = "docker", command = "nginx:latest" } })
add("iconFor", "a compose container", { row = { runtime = "docker", command = "docker-compose-web" } })
add("iconFor", "an unknown runtime", { row = { runtime = "beam.smp", commandFull = "beam" } })

local SERVER = { key = "pid:504", title = "shop", runtime = "node", pid = 504, pgid = 501, ports = { 3000, 3001 },
  cwd = "/Users/sam/Development/shop", command = "next-server (v16.2.1)", commandFull = "next-server (v16.2.1)",
  status = "up 2h", rss = 90100, tree = { { pid = 501, depth = 0, label = "/bin/zsh -c npm run dev" },
    { pid = 502, depth = 1, label = "npm run dev" }, { pid = 503, depth = 2, label = "node next dev" },
    { pid = 504, depth = 3, label = "next-server (v16.2.1)" }, { pid = 505, depth = 4, label = "node worker.js" },
    { pid = 506, depth = 3, label = "node inspect" } } }
local BOX = { key = "container:a1b2c3d4e5f6", title = "shop-web-1", runtime = "docker", containerId = "a1b2c3d4e5f6abcdef",
  containerName = "shop-web-1", ports = { 8000 }, command = "shop-web", status = "Up 2 hours", tree = {} }
local WATCH = { key = "pgid:700", title = "tools", runtime = "node", pid = 700, pgid = 700, ports = {},
  cwd = "/Users/sam/Development/tools", command = "node tsc --watch", commandFull = "node /x/tsc --watch", status = "up 3h",
  rss = 12000, tree = { { pid = 700, depth = 0, label = "node tsc" }, { pid = 701, depth = 1, label = "node tsserver" } } }
add("titleFor", "with ports", { row = SERVER })
add("titleFor", "without", { row = WATCH })
add("staticSubtitle", "a label", { row = SERVER, label = "next" })
add("staticSubtitle", "the runtime", { row = WATCH })
add("staticSubtitle", "a command that is the title", { row = { runtime = "docker", title = "x", command = "x", status = "" } })
for _, pct in ipairs({ 0, 0.04, 0.05, 3.14159, 9.99, 10, 145.6 }) do add("formatCpu", tostring(pct), { pct = pct }) end
add("liveSubtitle", "a reading", { row = SERVER, reading = { cpu = 12.5, rss = 150000 } })
add("liveSubtitle", "no cpu yet", { row = SERVER, reading = { rss = 150000 } })
add("liveSubtitle", "no reading", { row = SERVER })
add("liveSubtitle", "a container", { row = BOX })
add("subtitleFor", "both halves", { row = SERVER, label = "next", reading = { cpu = 1, rss = 2048 } })
add("subtitleFor", "live only", { row = { rss = 10 } })
add("subtitleFor", "too long", { row = { runtime = "node", pid = 1, command = string.rep("x", 200) }, reading = { cpu = 1 } })
add("keywordsFor", "a framework label", { row = SERVER, label = "next" })
add("keywordsFor", "a container", { row = BOX })
add("keywordsFor", "nothing", { row = {} })

add("listRows", "three rows, the scan's places", { rows = { SERVER, BOX, WATCH },
  readings = { { key = "pid:504", cpu = 2, rss = 100000 } } })
add("listRows", "sorted by load, places from the scan", { rows = { WATCH, SERVER, BOX }, scan = { SERVER, BOX, WATCH } })
add("listRows", "nothing running", { rows = {} })
add("confirmRows", "a message", { message = "6 processes, confirm to stop" })
add("byLoad", "scores, none and ties", { rows = { { key = "a" }, { key = "b" }, { key = "c" }, { key = "d" } },
  readings = { { key = "b", score = 0.5 }, { key = "c", score = 0 }, { key = "d", score = 0.5 } } })

add("extremes", "values", { values = { 3, 1, 4, 1, 5 } })
add("extremes", "none", { values = {} })
add("liveSpec", "a trail with a peak", { row = SERVER, reading = { cpu = 2, rss = 100000 },
  history = { { cpu = 1, rss = 90000 }, { cpu = 8, rss = 120000 }, { cpu = 2, rss = 100000 } } })
add("liveSpec", "idle under the floor", { row = SERVER, reading = { cpu = 0.5, rss = 100000 },
  history = { { cpu = 0.5, rss = 100000 }, { cpu = 0.2, rss = 100000 } } })
add("liveSpec", "no sample yet", { row = SERVER })
add("sections", "a server", { row = SERVER, home = HOME })
add("sections", "a container", { row = BOX, home = HOME })
add("sections", "a watcher outside home", { row = { cwd = "/opt/w", command = "w" }, home = HOME })
add("sections", "nothing to say", { row = { command = "" }, home = HOME })
add("treeFacts", "one", { tree = { { pid = 1 } } })
add("treeFacts", "six", { tree = SERVER.tree })
add("treeFacts", "none", {})
add("pidWidth", "mixed", { tree = { { pid = 7 }, { pid = 12345 }, {} } })
add("treeLines", "a chain with a sibling", { tree = SERVER.tree, width = 3 })
add("treeLines", "two roots, a child under the first", { tree = { { pid = 1, depth = 0, label = "a" },
  { pid = 2, depth = 1, label = "b" }, { pid = 3, depth = 2, label = "c" }, { pid = 40, depth = 0, label = "d" } }, width = 2 })
add("moreLine", "twelve", { count = 12 })

local function encode(v)
  local t = type(v)
  if v == nil then return "null" end
  if t == "boolean" then return tostring(v) end
  if t == "number" then
    if v == math.floor(v) and math.abs(v) < 2^53 then return string.format("%d", v) end
    return string.format("%.17g", v)
  end
  if t == "string" then return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"' end
  if #v > 0 or next(v) == nil then
    local parts = {}
    for i, x in ipairs(v) do parts[i] = encode(x) end
    return "[" .. table.concat(parts, ", ") .. "]"
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = encode(k) .. ": " .. encode(v[k]) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local out = {}
for i, c in ipairs(cases) do out[i] = "    " .. encode(c) end
local doc = '{\n  "kind": "processes.model",\n  "about": "The Processes plugin pure half, the tool output read, the rows each source builds, the merge, a stop\'s verdict, the sampler, the icons, the list rows and the pane\'s text, recorded from plugins/processes/model.lua by test/processes-record.lua, docs/DESIGN-APP-PROCESSES.md. theme-exempt, the hex values here are the brand tints of the process icons, ported from plugins/processes/model.lua.",\n  "cases": [\n'
  .. table.concat(out, ",\n") .. "\n  ]\n}\n"
os.execute('mkdir -p "' .. here .. 'fixtures/processes"')
local f = assert(io.open(here .. "fixtures/processes/model.json", "wb"))
f:write(doc)
f:close()
print("processes, recorded " .. #cases .. " case(s)")
