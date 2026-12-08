#!/bin/bash
#
# Run the Olm suite against the live configuration and print the report.
#
# The shape of this script is decided by one Hammerspoon fact. Opening a chooser from inside
# an `hs -c` call kills the ipc port, so the run cannot be a call that returns an answer. It
# is a call that SCHEDULES the run and returns at once, after which this script waits for a
# report file to appear. That is why there is a poll loop here rather than a single command.
#
# The lock is taken only if it is not already held by this worktree. A person testing by hand
# has usually acquired it already, and stealing it from under them to run a suite, then
# handing back a config they did not ask for, would be worse than reusing what is there.
#
# Usage
#   suite.sh                  every tier
#   suite.sh dry [--strict]   plain lua, no Hammerspoon, no lock, see drygate.sh below
#   suite.sh structure        the checks that need no screen, fast, safe to run any time
#   suite.sh surface          open and close every picker, takes over the screen briefly
#   suite.sh behaviour        the hand written per plugin scenarios
#   suite.sh input            posted leader chords, proving keys and not just actions

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
spoon="$(cd "$here/.." && pwd)"

tiers="${1:-all}"

# dry is answered before any of the machinery below runs, on purpose. Every other tier
# needs a live Hammerspoon and the lock that guards one, and dry exists specifically so a
# builder agent with neither can still catch a bad declaration, drygate.sh's own header
# says the rest. Answered here, by name, rather than folded into the lock and report
# dance below, so it stays true that this tier never starts Hammerspoon and never touches
# the lock, not merely that it happens to finish before either would matter.
#
# Two things run under this tier now. The plain Lua checks come first and their failure is
# the tier's failure, because a wrong number is a broken feature however well formed every
# manifest is, and because the one host they cover is the one this gate reports unknown on
# every run and therefore never checks at all.
if [ "$tiers" = "dry" ]; then
  shift
  . "$here/embedded-lua.sh"
  "$OLM_LUA" "$here/ranking.lua" || exit 1
  "$OLM_LUA" "$here/geometry.lua" || exit 1
  "$OLM_LUA" "$here/icons.lua" || exit 1
  "$OLM_LUA" "$here/leaders.lua" || exit 1
  "$OLM_LUA" "$here/chordkey.lua" || exit 1
  "$OLM_LUA" "$here/keyremap.lua" || exit 1
  "$OLM_LUA" "$here/keymap.lua" || exit 1
  "$OLM_LUA" "$here/keymap-person.lua" || exit 1
  "$OLM_LUA" "$here/leadersheet.lua" || exit 1
  "$OLM_LUA" "$here/systemsettings.lua" || exit 1
  "$OLM_LUA" "$here/rootmechanism.lua" || exit 1
  "$OLM_LUA" "$here/keypage.lua" || exit 1
  "$OLM_LUA" "$here/keyshare.lua" || exit 1
  "$OLM_LUA" "$here/repeattiming.lua" || exit 1
  "$OLM_LUA" "$here/chordtiming.lua" || exit 1
  "$OLM_LUA" "$here/appfocus.lua" || exit 1
  "$OLM_LUA" "$here/bridge.lua" || exit 1
  "$OLM_LUA" "$here/bridgeserve.lua" || exit 1
  "$OLM_LUA" "$here/settings.lua" || exit 1
  "$OLM_LUA" "$here/securefocus.lua" || exit 1
  "$OLM_LUA" "$here/securenotice.lua" || exit 1
  "$OLM_LUA" "$here/swiftview.lua" || exit 1
  "$OLM_LUA" "$here/rowlimit.lua" || exit 1
  "$OLM_LUA" "$here/panebackends.lua" || exit 1
  "$OLM_LUA" "$here/canvasbar.lua" || exit 1
  "$OLM_LUA" "$here/panelbackends.lua" || exit 1
  "$OLM_LUA" "$here/kbd.lua" || exit 1
  "$OLM_LUA" "$here/canvasfloatingpane.lua" || exit 1
  # The native pane's AppKit view tree, built from the library's own sources with the command
  # line tools. Exit 2 is a machine that has no compiler or no Hammerspoon to link against, said
  # and skipped, since the Lua above still covers everything that is not AppKit.
  "$here/swiftpane.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  # The same sources as the Swift package Olm.app builds on, with no Lua in it, and a list shown
  # from a fake source with no window, see swiftpackage.sh. Exit 2 is the same skip.
  "$here/swiftpackage.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  # The shared fixtures through Olm.app's Swift ports, see olmfixtures.sh. Exit 2 is the same skip.
  "$here/olmfixtures.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  # Olm.app's file index over a small folder of its own, see olmindex.sh. Exit 2 is the same skip.
  "$here/olmindex.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  # Olm.app's end of the bridge over a socket of its own, see olmbridge.sh. Exit 2 is the same skip.
  "$here/olmbridge.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  # Olm.app's keys, the resolver and the shadow's pairing, see olmkeys.sh. Exit 2 is the same skip.
  "$here/olmkeys.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  # The launcher's catalog built in Olm.app, see olmlauncher.sh. Exit 2 is the same skip.
  "$here/olmlauncher.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  # Bringing an app forward in Olm.app, see olmapps.sh. Exit 2 is the same skip.
  "$here/olmapps.sh"
  rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 2 ] || exit 1
  echo
  exec "$here/drygate.sh" "$@"
fi

# The config directory is two levels up from the spoon, and the checkout this spoon lives in
# is five, Olm.spoon then Spoons then .hammerspoon then hammerspoon then dotfiles.
config="$(cd "$spoon/../.." && pwd)"
worktree="$(cd "$spoon/../../../../.." && pwd)"
# The lock script lives in whichever checkout has one. A worktree carries its own copy, and
# when it does not, the checkout beside it does, since worktrees sit next to the repository.
devlock="$worktree/bin/hs-devlock"
[ -x "$devlock" ] || devlock="$(cd "$worktree/../.." 2>/dev/null && pwd)/mdj-env/bin/hs-devlock"

report="${TMPDIR:-/tmp}/olm-test-report.txt"

took_lock=0
cleanup() {
  if [ "$took_lock" -eq 1 ]; then
    echo "releasing the lock, putting your own config back"
    "$devlock" release >/dev/null 2>&1
  fi
}
trap cleanup EXIT

# Only take the lock if this worktree is not already the live config, so a hands on session
# that already acquired it keeps its hold and gets it back untouched.
live="$(hs -c 'return hs.configdir' 2>/dev/null | tail -1)"
if [ "$live" != "$config" ]; then
  if [ ! -x "$devlock" ]; then
    echo "cannot find hs-devlock, and this worktree is not the live config" >&2
    exit 1
  fi
  echo "putting this worktree live for the run"
  "$devlock" acquire || exit 1
  took_lock=1
  sleep 5
fi

rm -f "$report"

echo "starting the run, tiers, $tiers"
hs -c "local r = dofile('$spoon/test/runner.lua')
       local tiers = nil
       if '$tiers' ~= 'all' then tiers = { ['$tiers'] = true } end
       return r.run(spoon.Olm, { out = '$report', tiers = tiers }) .. ' scenarios queued'" 2>&1 | tail -1

# The run writes its report only when every scenario has finished, so the file appearing is
# the completion signal. Two minutes is far longer than a full run needs and exists only so a
# wedged Hammerspoon ends this script rather than hanging a terminal.
waited=0
while [ ! -f "$report" ]; do
  sleep 1
  waited=$((waited + 1))
  if [ "$waited" -ge 120 ]; then
    echo "the run never finished, no report after ${waited}s" >&2
    echo "check the Hammerspoon console, a raise before the first scenario leaves no file" >&2
    exit 1
  fi
done

echo
cat "$report"

# A failure count of zero is the only success. The manual items are not failures, they are
# work for a person, and a run with nothing but those still exits clean.
if grep -qE '^[0-9]+ passed, 0 failed' "$report"; then
  exit 0
fi
exit 1
