--- Shared helpers for the Processes sources.
---
--- Two sources shell out and both need the same timeout discipline, so the runner
--- lives here rather than being copied. It earns its place by having a second
--- consumer, which is the bar the design rules set before a helper is extracted.

local M = {}

local log = hs.logger.new("Processes", "info")

--- util.run(binary, args, timeoutSeconds, cb)
--- Run a command and hand its stdout to cb, or nil plus a reason on failure.
---
--- Always hs.task, never hs.execute. The picker redraws from the main thread and a
--- blocking shellout would stutter it, and the docker CLI in particular hangs
--- indefinitely while its daemon is starting, which would freeze Hammerspoon
--- outright. The timeout is the backstop for exactly that, it terminates the task
--- and reports rather than leaving the caller waiting on a callback that never
--- arrives.
---
--- ALWAYS the streaming form, never the plain buffered one, and this is not a
--- preference. An hs.task built with only a completion callback deadlocks once the
--- child writes more than a pipe buffer of output, because nothing drains the pipe
--- until the child exits and the child cannot exit until its writes are read. It
--- fails silently, the callback simply never arrives, which reads as a hang rather
--- than an error. Measured here, a full process table with command lines is around
--- 180KB, and the buffered form never returned at all while the streaming form
--- completed in 52 milliseconds. So the drain callback accumulates chunks and the
--- completion callback joins them, and the runner is safe at any output size.
---
--- Success is the exit code, not the presence of output. A clean exit that printed
--- nothing is a success, which matters because kill is silent when it works and an
--- output based test reported every successful stop as a failure. A non zero exit
--- that still printed something is also passed through, since some of these tools
--- exit non zero while producing usable output, and only a non zero exit with
--- nothing to show for it is reported as an error.
---
--- THE EXIT CALLBACK IS NOT THE END OF THE OUTPUT, and this is the subtle one. The
--- stream callback keeps firing after the completion callback has already run, so
--- reading the accumulated chunks the moment the task reports its exit can hand back
--- output that is truncated, or empty when every chunk is still in flight. The
--- completion callback's own stdout argument does not make up the difference, it was
--- measured at zero bytes in every single case, so there is nowhere else to look.
---
--- It shows up as an intermittent empty result rather than an error, which is what
--- makes it dangerous. A scan simply reports that nothing is running. Measured here
--- across a concurrent burst, a command that exits almost immediately lost its output
--- at the exit callback sixteen times out of twenty, and even ps and lsof lost theirs
--- once the picker had several sources scanning at once, which is exactly the normal
--- case. Running the same commands one at a time never reproduced it, which is why
--- this hid until a third source was added.
---
--- So the exit is treated as one more event rather than the finish line, and the
--- result is handed over only once the output has gone quiet for DRAIN_GRACE with the
--- task already exited. The late chunks were measured arriving within one millisecond
--- of the exit callback, so the grace is more than an order of magnitude above the
--- worst observed case, and it costs that much once per call rather than per chunk.
--- The overall timeout still bounds the whole thing, so a task that somehow never
--- goes quiet is abandoned rather than waited on forever.
local DRAIN_GRACE = 0.015

function M.run(binary, args, timeoutSeconds, cb)
  local done = false
  local timer
  local task
  local outChunks, errChunks = {}, {}
  local bytes, exitCode, drainTimer = 0, nil, nil

  local function finish(out, err)
    if done then return end
    done = true
    if timer then timer:stop() end
    if drainTimer then drainTimer:stop() end
    cb(out, err)
  end

  -- Wait for the output to stop growing before deciding anything. Re-arms itself
  -- whenever another chunk landed during the window, so a slow trickle is waited out
  -- rather than cut off, and settles after one grace period in the common case where
  -- everything had already arrived.
  local function settle()
    local seen = bytes
    drainTimer = hs.timer.doAfter(DRAIN_GRACE, function()
      if done then return end
      if bytes ~= seen then settle() return end
      local out = table.concat(outChunks)
      if exitCode == 0 or out ~= "" then
        finish(out, nil)
      else
        local stderr = table.concat(errChunks):gsub("%s+$", "")
        finish(nil, "exit " .. tostring(exitCode) .. (stderr ~= "" and (" " .. stderr) or ""))
      end
    end)
  end

  task = hs.task.new(binary,
    function(code)
      exitCode = code
      settle()
    end,
    function(_, stdout, stderr)
      if stdout and stdout ~= "" then
        outChunks[#outChunks + 1] = stdout
        bytes = bytes + #stdout
      end
      if stderr and stderr ~= "" then errChunks[#errChunks + 1] = stderr end
      return true
    end,
    args or {})

  if not task then
    cb(nil, "could not start " .. binary)
    return
  end

  if timeoutSeconds and timeoutSeconds > 0 then
    timer = hs.timer.doAfter(timeoutSeconds, function()
      if done then return end
      log.w(binary .. " timed out after " .. timeoutSeconds .. "s, abandoning")
      pcall(function() task:terminate() end)
      finish(nil, "timed out")
    end)
  end

  task:start()
end

-- Pending delayed steps, keyed so each releases only itself.
local pendingSteps = {}

--- util.after(delay, fn)
--- Run fn after delay, holding the timer until it fires.
---
--- Holding it is the whole point. A Hammerspoon timer is userdata whose finalizer stops
--- it, so a pending timer nothing refers to can be collected before it fires, and the
--- step then never happens with no error anywhere. Both sources use this for the pause
--- between signalling a process group and checking what survived, so losing one means a
--- stop that reports neither success nor failure and a row that never settles.
---
--- Keyed rather than a single slot, because stopping two processes in quick succession
--- leaves two checks outstanding and a later one must never cancel an earlier one.
--- Second consumer, so it is here rather than copied into both sources.
function M.after(delay, fn)
  local slot = {}
  pendingSteps[slot] = hs.timer.doAfter(delay, function()
    pendingSteps[slot] = nil
    fn()
  end)
end

--- util.etimeSeconds(s) -> number
--- Parse the elapsed time ps prints into seconds. BSD ps has no etimes keyword, so
--- the three width dependent forms it does print have to be parsed by hand. They
--- are MM:SS, HH:MM:SS, and DD-HH:MM:SS. Anything unrecognised reads as 0.
-- The pure helpers live in model.lua, docs/DESIGN-APP-PROCESSES.md, handed on here so every
-- caller keeps reading them from util.
local model = loadfile((debug.getinfo(1, "S").source:sub(2):match("(.*/)")) .. "model.lua")()
for _, name in ipairs({ "etimeSeconds", "humanDuration", "humanBytes", "basename", "dirname", "elide",
  "parseProcs", "orderGroup" }) do
  M[name] = model[name]
end
M.model = model

local PS, KILL = "/bin/ps", "/bin/kill"

-- Stops a process row's group, the group re-read now, the verdict the model's, TERM then KILL after
-- the grace period when anything survives, or KILL at once when forced. Both process sources call it.
function M.stopGroup(row, opts, policy, cb)
  opts = opts or {}
  local why = model.refuseTarget(row)
  if why then cb(false, why) return end
  M.run(PS, model.PROCS_ARGS, policy.timeout, function(out)
    local byPid, byPgid = model.parseProcs(out or "")
    local protected = { { pid = hs.processInfo and hs.processInfo.processID, name = "Hammerspoon" } }
    local v = model.stopVerdict(row, byPid, byPgid, opts, protected, policy.confirmAbove)
    if v.done then cb(true, v.message) return end
    if v.refused then cb(false, v.refused) return end
    if v.confirm then cb(false, v.confirm) return end
    local function signal(name, after)
      M.run(KILL, { "-" .. name, "--", v.target }, policy.timeout, function(_, err) after(err) end)
    end
    if v.signal == "KILL" then
      signal("KILL", function(err)
        cb(not err, model.stopMessage(err and "killFailed" or "killed", v.label, err))
      end)
      return
    end
    signal("TERM", function(err)
      if err then cb(false, model.stopMessage("stopFailed", v.label, err)) return end
      M.after(policy.grace, function()
        M.run(PS, model.GROUPS_ARGS, policy.timeout, function(out2)
          if model.survivors(out2 or "", row.pgid) == 0 then
            cb(true, model.stopMessage("stopped", v.label))
            return
          end
          signal("KILL", function(err2)
            if err2 then cb(false, model.stopMessage("wouldNotDie", v.label, err2))
            else cb(true, model.stopMessage("forced", v.label, nil, policy.grace)) end
          end)
        end)
      end)
    end)
  end)
end

function M.lines(s)
  return (s or ""):gmatch("[^\r\n]+")
end

return M
