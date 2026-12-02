#!/bin/bash
#
# The resolved config, everything init.lua hands Olm, compared with test/config.golden, the check of
# step 8.2 of docs/PLAN-STANDALONE.md that the config reads the same before and after its files moved
# to TOML, docs/DESIGN-APP-CONFIG.md. Offline, it needs no Hammerspoon, see config-golden.lua.
#
# Usage
#   config.sh           read the config each of the three ways config-golden.lua names and diff each
#                       against config.golden, exit 0 when all are identical, 1 on a difference
#   config.sh --update  overwrite config.golden with the TOML read, read every changed line with git diff

set -uo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$here/embedded-lua.sh"
golden="$here/config.golden"
out="$(mktemp)"
trap 'rm -f "$out" "$out.diff"' EXIT
dump() {
  if ! "$OLM_LUA" "$here/config-golden.lua" "$1" >"$out" 2>&1; then
    sed 's/^/  /' "$out" >&2
    echo "config, the resolved config could not be read the $1 way" >&2
    exit 1
  fi
}
if [ "${1:-}" = "--update" ]; then
  dump toml
  cp "$out" "$golden"
  echo "config, config.golden written from the TOML, $(wc -l <"$golden" | tr -d ' ') line(s)"
  exit 0
fi
status=0
for way in toml toml-lua init; do
  dump "$way"
  if diff -u "$golden" "$out" >"$out.diff"; then
    echo "config, read the $way way, matches config.golden, $(wc -l <"$golden" | tr -d ' ') line(s)"
  else
    sed 's/^/  /' "$out.diff" >&2
    echo "config, read the $way way, differs from config.golden, read the lines above" >&2
    status=1
  fi
done
"$OLM_LUA" "$here/config-sides.lua" || status=1
exit $status
