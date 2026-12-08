#!/bin/bash
#
# Records every calls fixture again, steps 0.3b to 0.3e of docs/PLAN-STANDALONE.md. Each one is the
# calls an existing test made into a module, see fixtures-record.lua, so a change made on purpose
# to the bottom bar, the keymap, the remap or the list keys is recorded again here, the way
# goldens.sh --update refreshes the goldens, and every changed line is read before it is committed.
# The bottom bar is recorded from keymap-person.lua, which reads keymap.toml, so a change to
# the person's keymap is recorded again here too, as it is refreshed in keys.golden.
#
# The fixture keymaps run through the dry gate's own composition run, drygate-composerun.lua, with
# the keycode table in fixtures/keys/keycodes.lua, since the run's stand in invents a code the
# first time a name is asked, which a recording cannot carry. Each run's output is compared with
# that keymap's golden, so recording is shown to change nothing the run does.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
spoon="$(cd "$here/.." && pwd -P)"
config="$(cd "$spoon/../.." && pwd -P)"
. "$here/embedded-lua.sh"
cd "$spoon" || exit 1

status=0
record() { "$OLM_LUA" test/fixtures-record.lua "$@" 2>&1 | grep -E '^(recorded|dropped)' | sed 's/^/  /' || true; }

echo "fixtures-record, the remap, the keymap rules and the bottom bar"
record test/fixtures/keys/remap.json test/keyremap.lua lib/keyremap.lua=allocate
record test/fixtures/keys/rules.json test/keymap.lua 'lib/keymap.lua=*'
record test/fixtures/bar/person.json test/keymap-person.lua lib/hints.lua=bottomBarModel,rowsFor
record test/fixtures/keys/reader.json test/keymap-person.lua 'lib/keymap.lua=readConfig,forSide,parseChord'

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
for f in keymap-fixture keymap-fixture-roles keymap-fixture-lists keymap-fixture-listrole \
  keymap-fixture-listleaders keymap-fixture-heldkeys keymap-fixture-modhyper; do
  mkdir -p "$work/$f"
  echo "fixtures-record, $f"
  DRYGATE_KEYCODES="$spoon/test/fixtures/keys/keycodes.lua" DRYGATE_BINDS=fixture \
    DRYGATE_KEYMAP_FIXTURE="$spoon/test/$f.lua" "$OLM_LUA" test/fixtures-record.lua \
    "test/fixtures/keys/$f.json" test/drygate-composerun.lua \
    'lib/keymap.lua=readConfig,build,applyLists,fieldMods,leadersInUse,fallbackLeaders,navigationProblems' \
    lib/nav.lua=fieldKeys lib/keyremap.lua=allocate -- "$spoon/" "$config" "$work/$f" \
    >"$work/$f.out" 2>"$work/$f.err"
  grep -E '^(recorded|dropped)' "$work/$f.err" | sed 's/^/  /'
  if ! diff -q "$work/$f.out" "test/$f.keys.golden" >/dev/null; then
    echo "  the run under the recorder differs from test/$f.keys.golden, so this recording is not trusted" >&2
    status=1
  fi
done

# Every list's surface block as the root hands it to lib/surface.lua, and the block it builds, which
# Olm.app's CoreSurfaces and Surfaces are held to, step 8.6b.
mkdir -p "$work/surfaces"
echo "fixtures-record, surfaces"
DRYGATE_KEYCODES="$spoon/test/fixtures/keys/keycodes.lua" DRYGATE_BINDS=fixture \
  DRYGATE_KEYMAP_FIXTURE="$spoon/test/keymap-fixture.lua" "$OLM_LUA" test/fixtures-record.lua \
  test/fixtures/keys/surfaces.json test/drygate-composerun.lua lib/surface.lua=context \
  -- "$spoon/" "$config" "$work/surfaces" >"$work/surfaces.out" 2>"$work/surfaces.err"
grep -E '^(recorded|dropped)' "$work/surfaces.err" | sed 's/^/  /'
if ! diff -q "$work/surfaces.out" "test/keymap-fixture.keys.golden" >/dev/null; then
  echo "  the run under the recorder differs from test/keymap-fixture.keys.golden, so this recording is not trusted" >&2
  status=1
fi

# Each leader's cheat sheet, its rows and the sections the sheet host builds, which Olm.app's
# SheetModel is held to, step 8.6d, over three fixture keymaps and never the person's, whose app
# rows would describe one machine.
for f in keymap-fixture keymap-fixture-roles keymap-fixture-modhyper; do
  echo "fixtures-record, sheets of $f"
  mkdir -p "$work/sheets-$f"
  if DRYGATE_KEYCODES="$spoon/test/fixtures/keys/keycodes.lua" DRYGATE_VIEWS=sheetdata \
    DRYGATE_KEYMAP_FIXTURE="$spoon/test/$f.lua" "$OLM_LUA" test/drygate-composerun.lua "$spoon/" "$config" \
    "$work/sheets-$f" >"$work/sheets-$f.json" 2>"$work/sheets-$f.err" && [ -s "$work/sheets-$f.json" ]; then
    cp "$work/sheets-$f.json" "test/fixtures/keys/sheets-$f.json"
    echo "  recorded test/fixtures/keys/sheets-$f.json"
  else
    echo "  the sheets of $f could not be recorded" >&2
    status=1
  fi
done
exit $status
