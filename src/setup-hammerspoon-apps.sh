#!/bin/bash
set -euo pipefail

# Give Olm this machine's own data, its Hyper app keys, its display profiles and its pieces.
#
#   setup-hammerspoon-apps.sh            copy this machine's files into place
#   setup-hammerspoon-apps.sh --capture  give this machine files of its own, from what it has now
#   setup-hammerspoon-apps.sh --discard  copy over a file that was edited by hand, losing the edit
#
# Which app a Hyper key reaches and how the monitors are arranged differ between machines, so
# neither is in the stowed config. machines/<name>/hammerspoon-<kind>.toml holds a machine's own,
# and machines/default/hammerspoon-<kind>.toml what a machine with none takes, for apps the ones
# macOS ships and the Brewfile installs, for displays nothing. Each kind is copied to
# ~/.config/olm/machine/<kind>.toml, which Olm reads through lib/config.lua, and the module's
# NO-FOLD keeps ~/.config/olm a real directory so the copies never land in this checkout. Olm's
# docs/DESIGN-APP-CONFIG.md has the layout.
#
# During Olm's step 8.2 a machine's own file may still be Lua, hammerspoon-<kind>.lua, since only
# the machine a session runs on is its to convert. Such a file is copied as before to
# ~/.hammerspoon/machine-<kind>.lua, which lib/config.lua reads when there is no TOML copy, and
# --capture on that machine converts it. A file of each form for one kind takes the TOML.
#
# A copy is this repository's output, so a change made to it by hand would be lost on the next
# run. Each copy is remembered beside it as .<copy name>.copied, and a copy that differs from what
# was last written is refused rather than overwritten, naming the file to move the change into.
# --discard overwrites it anyway. An app key written into the shared keymap is said the same way,
# since it reaches every machine rather than this one. Both are closing notes rather than
# failures, so a setup run goes on, and a run alone exits nonzero so the refusal is not missed.
#
# --capture writes machines/<this machine>/hammerspoon-<kind>.toml for each kind this machine has
# no TOML file of yet. A Lua file of its own is converted by lib/machine-toml.lua, which needs lua,
# and is left in place for the person to remove once the TOML is read and committed. With no file
# of its own, the copy in place now is taken, or the default on a machine that never had one. Edit
# the new file, run this again without the flag, and commit it. Only the machine it runs on is
# written, never another one.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
CONFIG_DIR="$HOME/.hammerspoon"
OLM_DIR="$HOME/.config/olm"
MACHINE_DIR="$OLM_DIR/machine"
KEYMAPS=("$ROOT/dotfiles/hammerspoon/.hammerspoon/config/keymap.lua" "$ROOT/dotfiles/olm/.config/olm/keymap.toml")
KINDS="apps displays"

# shellcheck source=lib/backup.sh
source "$SCRIPT_DIR/lib/backup.sh"

machine="$("$SCRIPT_DIR/machine.sh" name)"

mode=""
case "${1:-}" in
    "") ;;
    --capture | --discard) mode="$1" ;;
    *) echo "usage: setup-hammerspoon-apps.sh [--capture | --discard]" >&2; exit 2 ;;
esac

# The file this machine takes for one kind, its own before the default and TOML before Lua.
source_for() {
    local kind="$1" dir ext
    for dir in "machines/$machine" machines/default; do
        for ext in toml lua; do
            if [[ -f "$ROOT/$dir/hammerspoon-$kind.$ext" ]]; then
                echo "$ROOT/$dir/hammerspoon-$kind.$ext"
                return
            fi
        done
    done
}

if [[ "$mode" == "--capture" ]]; then
    wrote=0
    for kind in $KINDS; do
        own="$ROOT/machines/$machine/hammerspoon-$kind.toml"
        if [[ -f "$own" ]]; then
            echo "machines/$machine/hammerspoon-$kind.toml already exists, edit it rather than capturing again"
            continue
        fi
        # A Lua file of this machine's own, or else the Lua copy in place, is converted. The TOML
        # copy in place, or else the default, is taken as it is.
        lua_from="$ROOT/machines/$machine/hammerspoon-$kind.lua"
        [[ -f "$lua_from" ]] || lua_from=""
        if [[ -z "$lua_from" && ! -f "$MACHINE_DIR/$kind.toml" && -f "$CONFIG_DIR/machine-$kind.lua" ]]; then
            lua_from="$CONFIG_DIR/machine-$kind.lua"
        fi
        mkdir -p "$(dirname "$own")"
        if [[ -n "$lua_from" ]]; then
            if ! command -v lua > /dev/null; then
                echo "Error: converting $lua_from to TOML needs lua, which this machine's tools row in machines/ gives through mise" >&2
                exit 1
            fi
            tmp="$(mktemp "$own.XXXXXX")"
            if ! lua "$SCRIPT_DIR/lib/machine-toml.lua" "$kind" "$lua_from" > "$tmp"; then
                rm -f "$tmp"
                exit 1
            fi
            mv "$tmp" "$own"
            echo "Wrote machines/$machine/hammerspoon-$kind.toml, converted from $lua_from"
            [[ "$lua_from" == "$ROOT/"* ]] && echo "Read it, then remove ${lua_from#"$ROOT"/} and commit both, since the TOML is the one taken"
        else
            from="$MACHINE_DIR/$kind.toml"
            [[ -f "$from" ]] || from="$ROOT/machines/default/hammerspoon-$kind.toml"
            cp "$from" "$own"
            echo "Wrote machines/$machine/hammerspoon-$kind.toml from $from"
        fi
        wrote=1
    done
    if [[ $wrote -eq 1 ]]; then
        echo "Add this machine's own lines to it, run $0 to apply them, and commit it"
    fi
    exit 0
fi

if [[ -L "$CONFIG_DIR" || -L "$OLM_DIR" ]]; then
    echo "Error: ~/.hammerspoon or ~/.config/olm is a symlink, so a copy would land in this checkout. Run src/setup-stow-dotfiles.sh, which makes both real directories." >&2
    exit 1
fi

# Writes one file of this step's output only on a difference, refusing a copy edited by hand. The
# last argument says whether a hand edit is refused, since pieces are rewritten whatever they hold.
place() {
    local src="$1" out="$2" label="$3" guard="$4"
    local stamp
    stamp="$(dirname "$out")/.$(basename "$out").copied"
    if [[ -f "$out" ]] && cmp -s "$src" "$out"; then
        echo "Olm $label already match"
        [[ "$guard" == guard ]] && cp "$src" "$stamp"
        return 0
    fi
    # A copy that is neither what was last written nor absent was changed by hand.
    if [[ "$guard" == guard && -f "$out" && "$mode" != "--discard" ]] && ! { [[ -f "$stamp" ]] && cmp -s "$stamp" "$out"; }; then
        return 1
    fi
    local tmp
    tmp="$(mktemp "$(dirname "$out")/.$(basename "$out").XXXXXX")"
    cp "$src" "$tmp"
    chmod 644 "$tmp"
    mv "$tmp" "$out"
    [[ "$guard" == guard ]] && cp "$src" "$stamp"
    echo "Olm $label written"
}

refused=0
for kind in $KINDS; do
    src="$(source_for "$kind")"
    label="${src#"$ROOT"/}"
    if [[ "$src" == *.toml ]]; then
        if [[ ! -d "$OLM_DIR" ]]; then
            echo "Error: ~/.config/olm is missing. Stow the olm package first." >&2
            exit 1
        fi
        mkdir -p "$MACHINE_DIR"
        out="$MACHINE_DIR/$kind.toml"
        shown="~/.config/olm/machine/$kind.toml"
    else
        if [[ ! -d "$CONFIG_DIR" ]]; then
            echo "Error: ~/.hammerspoon is missing. Stow the hammerspoon package first." >&2
            exit 1
        fi
        out="$CONFIG_DIR/machine-$kind.lua"
        shown="~/.hammerspoon/machine-$kind.lua"
    fi
    if ! place "$src" "$out" "$kind, $shown from $label," guard; then
        mdj_note "$shown was edited by hand and was left as it is. Move the change into machines/$machine/hammerspoon-$kind.toml, after src/setup-hammerspoon-apps.sh --capture if that file does not exist, and run src/setup-hammerspoon-apps.sh again, or drop it with src/setup-hammerspoon-apps.sh --discard"
        refused=1
    fi
done

# The pieces of this machine the running config reads, which Olm cannot ask machines/ for, written
# as ~/.config/olm/machine/pieces.toml, and as ~/.hammerspoon/machine-pieces.lua while the Lua
# config is the way back, Olm's step 8.2. They are this step's output rather than a copy, so they
# are rewritten whenever they differ and never refused. Today that is olmapp alone, whether Olm.app
# takes a tool's key here, Olm's docs/PLAN-STANDALONE.md step 1.2.
olmapp="$("$SCRIPT_DIR/machine.sh" get olmapp)"
tmp_pieces="$(mktemp)"
trap 'rm -f "$tmp_pieces"' EXIT
if [[ -d "$OLM_DIR" ]]; then
    mkdir -p "$MACHINE_DIR"
    printf '# Written by src/setup-hammerspoon-apps.sh from machines/, never by hand.\nolmapp = "%s"\n' "$olmapp" > "$tmp_pieces"
    place "$tmp_pieces" "$MACHINE_DIR/pieces.toml" "pieces, ~/.config/olm/machine/pieces.toml from machines/," free
fi
if [[ -d "$CONFIG_DIR" ]]; then
    printf -- '-- Written by src/setup-hammerspoon-apps.sh from machines/, never by hand.\nreturn {\n  olmapp = "%s",\n}\n' "$olmapp" > "$tmp_pieces"
    place "$tmp_pieces" "$CONFIG_DIR/machine-pieces.lua" "pieces, ~/.hammerspoon/machine-pieces.lua from machines/," free
fi

# An app key in the shared keymap reaches every machine, which is what these files exist to avoid.
for keymap in "${KEYMAPS[@]}"; do
    [[ -f "$keymap" ]] || continue
    lines="$(grep -nE '^[[:space:]]*(\["[^"]+"\]|"[^"]+")[[:space:]]*=[[:space:]]*"apptoggler\.' "$keymap" | cut -d: -f1 | paste -sd, - || true)"
    if [[ -n "$lines" ]]; then
        mdj_note "${keymap#"$ROOT"/} binds an app directly on line $lines, which reaches every machine. Move it into machines/$machine/hammerspoon-apps.toml and run src/setup-hammerspoon-apps.sh, or remove it"
        refused=1
    fi
done

# Inside setup.sh the notes carry the refusal, alone the exit status does too.
[[ -n "${MDJ_RUN_NOTES:-}" ]] && exit 0
exit $refused
