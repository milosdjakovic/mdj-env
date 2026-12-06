--- Processes source, development runtimes holding no port.
---
--- The other half of the picture. The ports source can only see a process that
--- holds a listening socket, so everything you leave running that never binds one
--- is invisible to it. A watch build, a test runner waiting on a file change, a
--- compiler that wedged, a worker orphaned when its parent went away. Those cost
--- the same memory and the same fan noise as a dev server and nothing else on the
--- machine will tell you they are there, because a process list shows them as one
--- more "node" among six hundred rows.
---
--- Identity is built the same way, cwd first and the command line as supporting
--- detail, for the same argv rewriting reason. A webpack watcher on this machine
--- reports itself as "webpack" while the kernel still calls it node, and its cwd is
--- the only field that names the project.
---
--- Rows sit in the tier below the port holders and the containers. A thing holding
--- a port is what you are usually hunting, so a portless watcher should never push
--- one down the list.
---
--- The selection rule is the same two policy keys the listener source reads, ANDed
--- rather than ORed. A port is strong evidence on its own and a listener can afford
--- to qualify on either half, but with the port gone each half alone is far too
--- weak. On this machine the working directory half alone would surface nine biome
--- language servers, a sourcekit-lsp, and four MCP servers, because an editor and
--- an agent both inherit the cwd of whatever opened them. So a portless process
--- qualifies only when its kernel process name is on the allowlist AND its working
--- directory sits under a dev root, and the price of that is an unfamiliar
--- toolchain no longer being caught for free.
---
--- Rows are one per process group rather than one per process, since a watch build
--- is a tree exactly like a dev server is. The shallowest qualifying member
--- represents it, so the row still reads as the thing you started rather than as a
--- hashed build worker underneath it, and the whole group travels on the row
--- because the whole group is what a stop takes.
---
--- The order of the three shellouts is where the cost lives, see the AGENTS.md
--- beside this spoon for the measurements behind it.

local sourcePath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local util = loadfile(sourcePath .. "../util.lua")()

local M = {}
local model = util.model

M.name = "runtimes"

local PS = "/bin/ps"
local LSOF = "/usr/sbin/lsof"

M._policy = model.policy({}, os.getenv("HOME"))

function M.configure(opts)
  M._policy = model.policy(opts, os.getenv("HOME"))
  return M
end

function M.available()
  if not hs.fs.attributes(PS) then return false, "ps not found" end
  if not hs.fs.attributes(LSOF) then return false, "lsof not found" end
  local why = model.unconfigured(M.name, M._policy)
  if why then return false, why end
  return true
end

-- The process table and this user's kernel names read side by side, the cwd read only for the
-- candidates the allowlist leaves, and the rows built by the model.
function M.scan(cb)
  local ok, reason = M.available()
  if not ok then cb({}, reason) return end
  local policy = M._policy
  local procsByPid, procsByPgid, names
  local function join()
    if not procsByPid or not names then return end
    local candidates, pids = model.runtimeCandidates(names, procsByPid, policy)
    if #pids == 0 then cb({}) return end
    util.run(LSOF, model.cwdArgs(pids), policy.timeout, function(out)
      cb(model.runtimeRows(candidates, procsByPid, procsByPgid, model.parseCwds(out or ""), policy, os.time()))
    end)
  end
  util.run(PS, model.PROCS_ARGS, policy.timeout, function(out)
    procsByPid, procsByPgid = model.parseProcs(out or "")
    join()
  end)
  util.run(PS, model.namesArgs(os.getenv("USER")), policy.timeout, function(out)
    names = model.parseNames(out or "")
    join()
  end)
end

function M.stop(row, opts, cb)
  util.stopGroup(row, opts, M._policy, cb)
end

return M
