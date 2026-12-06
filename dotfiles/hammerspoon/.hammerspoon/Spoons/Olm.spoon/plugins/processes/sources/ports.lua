--- Processes source, local listening processes.
---
--- Discovers development servers by the socket they hold. A process listening on a
--- TCP port, owned by you, whose runtime is one you develop in or whose working
--- directory sits under a dev root. Port and working directory are the two things
--- you actually identify a server by and the two things a process list normally
--- throws away, which is the whole reason this source leads with them.
---
--- The working directory matters more than it looks. Node routinely rewrites its
--- own argv, so the command line of a running next dev reads "next-server
--- (v16.2.11)" and names no project at all, while its cwd names the project
--- exactly. So identity here is built from cwd first and the command line is only
--- ever supporting detail.
---
--- Stopping signals the process GROUP, not the pid. A dev server is the leaf of a
--- supervisor chain, a shell into a package manager into a runtime into the server,
--- and killing the leaf either gets it restarted by the parent or leaves the rest
--- orphaned holding memory. Every member of that chain shares one process group, so
--- the group is both the correct thing to signal and the correct thing to show
--- before signalling.

local sourcePath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local util = loadfile(sourcePath .. "../util.lua")()

local M = {}
local model = util.model

M.name = "ports"

local LSOF = "/usr/sbin/lsof"
local PS = "/bin/ps"

M._policy = model.policy({}, os.getenv("HOME"))

-- The policy is the person's, read once by the spoon root and handed in here.
function M.configure(opts)
  M._policy = model.policy(opts, os.getenv("HOME"))
  return M
end

function M.available()
  if not hs.fs.attributes(LSOF) then return false, "lsof not found" end
  if not hs.fs.attributes(PS) then return false, "ps not found" end
  local why = model.unconfigured(M.name, M._policy)
  if why then return false, why end
  return true
end

-- The listeners and the process table read side by side, then the cwd of each listener left, and
-- the rows built by the model.
function M.scan(cb)
  local ok, reason = M.available()
  if not ok then cb({}, reason) return end
  local policy = M._policy
  local listeners, procsByPid, procsByPgid
  local function join()
    if not listeners or not procsByPid then return end
    local pids = model.listenerPids(listeners, policy)
    if #pids == 0 then cb({}) return end
    util.run(LSOF, model.cwdArgs(pids), policy.timeout, function(out)
      cb(model.portRows(pids, listeners, procsByPid, procsByPgid, model.parseCwds(out or ""), policy, os.time()))
    end)
  end
  util.run(LSOF, model.listenArgs(os.getenv("USER")), policy.timeout, function(out)
    listeners = model.parseListeners(out or "")
    join()
  end)
  util.run(PS, model.PROCS_ARGS, policy.timeout, function(out)
    procsByPid, procsByPgid = model.parseProcs(out or "")
    join()
  end)
end

function M.stop(row, opts, cb)
  util.stopGroup(row, opts, M._policy, cb)
end

return M
