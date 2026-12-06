--- Processes source, docker containers.
---
--- Exists because a port scan alone is actively misleading on a machine that runs
--- containers. Every published container port is held by one long lived proxy
--- process, so the raw listener view shows the same daemon a dozen times over and
--- the only thing it offers to stop is Docker Desktop itself, which is never what
--- you meant. This source claims those ports first and republishes them as named
--- containers, so the port you are hunting resolves to the container that owns it
--- and stopping it stops that container alone.
---
--- Ownership of a port is all the engine needs to know. It drops any later row
--- whose ports are already claimed, so the collapse happens without the engine
--- learning the word docker, and a machine with no containers simply produces no
--- claims and changes nothing.

local sourcePath = debug.getinfo(1, "S").source:sub(2):match("(.*/)")
local util = loadfile(sourcePath .. "../util.lua")()

local M = {}
local model = util.model

M.name = "docker"
M.tool = "docker"

M._timeout = 5
M._grace = 3

-- The docker CLI's absolute path, resolved by the dependency door and handed in by the spoon root.
local cli = nil

function M.configure(opts)
  opts = opts or {}
  M._timeout = opts.timeoutSeconds or M._timeout
  M._grace = opts.graceSeconds or M._grace
  cli = opts.path or cli
  return M
end

function M.available()
  if not cli then return false, "docker cli not found" end
  return true
end

function M.scan(cb)
  if not cli then cb({}, "docker cli not found") return end
  util.run(cli, model.DOCKER_ARGS, M._timeout, function(out, err)
    if not out then cb({}, err) return end
    cb(model.containerRows(out))
  end)
end

function M.stop(row, opts, cb)
  opts = opts or {}
  if not cli then cb(false, "docker cli not found") return end
  local call = model.dockerStop(row, opts.force, M._grace, M._timeout)
  if not call then cb(false, "refusing, no container on this row") return end
  util.run(cli, call.args, call.budget, function(_, err)
    cb(not err, model.dockerMessage(row, opts.force, err))
  end)
end

return M
