#!/bin/bash
set -uo pipefail

# Reconcile what the modules declare against what this repository knows how to install and
# against what is actually on this machine.
#
# This script is deliberately dumb. It compares sets and reports, and it never guesses, never
# edits the Brewfile, and never installs anything. Deciding whether something is a real
# dependency, and how a name maps to an install, is judgment that belongs to a person or to
# Claude following the rules in AGENTS.md. This half only makes the result impossible to drift
# without anyone noticing.
#
# It is module agnostic on purpose. It reads each module's generated manifest and knows no
# module by name, so a future config joins in by writing a manifest and needs no change here.
#
# Structural gaps are errors, because they are defects in the repository and identical on
# every machine. A tool being absent from this particular machine is only a warning, since an
# optional tool may legitimately not be wanted here, and failing on that would teach you to
# ignore the output.
#
# Exit codes. 0 clean, 1 at least one structural gap.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# This file is the one place the install verbs are written out in full, so it matches its own
# pattern and has to sit the scan out. Excluded by path rather than by a marker comment, since
# a marker is something a future leak could copy.
SELF="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"
MAP="$ROOT/DEPENDENCIES.map"
BREWFILE="$ROOT/Brewfile"
DOTFILES="$ROOT/dotfiles"

errors=0
warnings=0

say()  { printf '%s\n' "$1"; }
err()  { printf '  ERROR  %s\n' "$1"; errors=$((errors + 1)); }
warn() { printf '  WARN   %s\n' "$1"; warnings=$((warnings + 1)); }
info() { printf '  note   %s\n' "$1"; }

# Strip comments and blank lines, and trim each pipe separated field, so every reader below
# works on clean records.
records() {
    [[ -f "$1" ]] || return 0
    awk -F'|' '
        { sub(/^[ \t]+/, ""); }
        /^#/ || /^$/ { next }
        {
            out = "";
            for (i = 1; i <= NF; i++) {
                f = $i;
                gsub(/^[ \t]+|[ \t]+$/, "", f);
                out = out (i > 1 ? "|" : "") f;
            }
            print out;
        }
    ' "$1"
}

# Field N of a record, split in the shell, since it runs thousands of times and a pipe through cut
# for each was a large part of this check's time. A record has no field past the last bar.
field() { local IFS='|' f; read -ra f <<<"$1"; printf '%s\n' "${f[$(($2 - 1))]:-}"; }

# A module this machine switched off under machines/ is not expected here, so what it declares is
# neither missing nor ungranted. Asked through src/machine.sh, the one reader of machines/, and
# keyed by module name, so only a module that is also a machines/ piece can ever be off.
module_off() { [[ "$("$SCRIPT_DIR/machine.sh" get "$1" 2>/dev/null)" == "off" ]]; }

# True when git ignores a path, used to keep every recursive scan below on files this
# repository actually tracks. A plugin manager such as tpm installs third party files into a
# gitignored folder inside a module, a vendored README that names a brew command or a script
# that hardcodes a package manager path, and those are machine state rather than this
# repository's source. Every rule below reports a defect meant to be identical on every
# machine, which a runtime install is not, so a scan must not read one. git is the one
# authority on what is ours, and it is a declared dependency of this repository anyway. When
# git cannot answer, outside a checkout say, check-ignore exits nonzero and the path counts as
# ours, which only ever restores the older unfiltered behaviour and never hides a tracked file.
ignored() { git -C "$ROOT" check-ignore -q "$1" 2>/dev/null; }

# Every recursive scan below goes through mdj_scan, which reads only the files git lists, so an
# ignored folder is never walked at all. ignored() above stays for paths that arrive some other way.
# shellcheck source=lib/scan.sh
source "$SCRIPT_DIR/lib/scan.sh"

#-------------------------------------------------------------------------------
# Regenerate every module manifest, so a stale one cannot pass unnoticed
#-------------------------------------------------------------------------------

# A collector says which of two things went wrong by its exit status, and this layer needs the
# distinction rather than one undifferentiated failure. Status 2 means it cannot run on THIS
# machine, a tool of its own is absent, which is a machine fact and so a warning here. Any other
# nonzero status means the declarations it read are wrong, which is a repository defect and
# identical on every machine, so an error.
#
# Its own diagnostics are shown rather than discarded. They used to go to /dev/null, which was
# nearly harmless while a collector could only fail by being unreadable, and became a real loss
# once one of them started reporting which plugin and which field is wrong. A failure that names
# nothing is a failure somebody has to reproduce by hand.
CANNOT_RUN_HERE=2

say "==> Refreshing module manifests"
stale=0
unchecked=0
while IFS= read -r collector; do
    module_dir="$(dirname "$collector")"
    module="$(basename "$module_dir")"
    manifest="$module_dir/DEPENDENCIES"
    before="$(mktemp)"
    complaint="$(mktemp)"
    [[ -f "$manifest" ]] && cp "$manifest" "$before"
    "$collector" >/dev/null 2>"$complaint"
    status=$?
    if [[ $status -eq $CANNOT_RUN_HERE ]]; then
        warn "$module, its manifest could not be regenerated on this machine, so a stale one would not be caught here"
        while IFS= read -r line; do say "         $line"; done <"$complaint"
        unchecked=$((unchecked + 1))
    elif [[ $status -ne 0 ]]; then
        err "$module, its dependencies-collect failed to run"
        while IFS= read -r line; do say "         $line"; done <"$complaint"
    elif [[ -s "$before" ]] && ! cmp -s "$before" "$manifest"; then
        err "$module, its DEPENDENCIES was stale and has been regenerated, review and commit it"
        stale=$((stale + 1))
    fi
    rm -f "$before" "$complaint"
done < <(find "$DOTFILES" -maxdepth 2 -name dependencies-collect -type f | sort)
# Only claimed when every module was actually regenerated. A module that could not be checked has
# no business being counted as current, which is the difference between a check and a reassurance.
[[ $stale -eq 0 && $unchecked -eq 0 ]] && say "  all module manifests current"

#-------------------------------------------------------------------------------
# Read every module manifest into one declared set
#-------------------------------------------------------------------------------

# Every module manifest, plus this layer's own. This layer owns the map and the Brewfile, but
# the tools its setup scripts call are declared like anything else, otherwise they are the one
# category nothing checks. The module name falls out of the directory either way.
manifests=()
while IFS= read -r found_manifest; do
    manifests+=("$found_manifest")
done < <(find "$DOTFILES" -maxdepth 2 -name DEPENDENCIES -type f | sort)
[[ -f "$ROOT/src/DEPENDENCIES" ]] && manifests+=("$ROOT/src/DEPENDENCIES")

declared_names=()
declared_lines=()
for manifest in "${manifests[@]}"; do
    module="$(basename "$(dirname "$manifest")")"
    while IFS= read -r record; do
        [[ -z "$record" ]] && continue
        declared_names+=("$(field "$record" 1)")
        declared_lines+=("$module|$record")
    done < <(records "$manifest")
done

if [[ ${#declared_names[@]} -eq 0 ]]; then
    say ""
    say "No module declares any dependency yet, nothing to reconcile."
    exit 0
fi

has() {
    local needle="$1"; shift
    local item
    for item in "$@"; do [[ "$item" == "$needle" ]] && return 0; done
    return 1
}

mapped_names=()
while IFS= read -r record; do
    [[ -z "$record" ]] && continue
    mapped_names+=("$(field "$record" 1)")
done < <(records "$MAP")

# What the map says provides a name. Used by the package kind below, which cannot be proven by
# a filesystem probe and has to ask the package manager this layer owns.
map_detail() { records "$MAP" | awk -F'|' -v n="$1" '$1 == n { print $3; exit }'; }
map_origin() { records "$MAP" | awk -F'|' -v n="$1" '$1 == n { print $2; exit }'; }

# Whether Homebrew has a package installed, read from the prefix Homebrew names rather than
# asked with brew list. brew list refreshes Homebrew's package index first, and an account that
# does not own the prefix cannot take the lock that needs, so on a Mac where Homebrew belongs to
# another account every package read as absent. An installed formula has a link under opt, a
# tap's formula under its own short name, and an installed cask a folder under Caskroom.
# decisions/homebrew-owner.md has it.
brew_has() {
    local prefix
    prefix="$(brew --prefix 2>/dev/null)" || return 1
    case "$1" in
        cask) [[ -d "$prefix/Caskroom/$2" ]] ;;
        *)    [[ -e "$prefix/opt/${2##*/}" ]] ;;
    esac
}

#-------------------------------------------------------------------------------
# Check one, a declared tool with no entry in the install map
#-------------------------------------------------------------------------------

say ""
say "==> Declared tools without an install mapping"
missing_map=0
for name in "${declared_names[@]}"; do
    if ! has "$name" ${mapped_names[@]+"${mapped_names[@]}"}; then
        err "$name is declared by a module but DEPENDENCIES.map does not say where it comes from"
        missing_map=$((missing_map + 1))
    fi
done
[[ $missing_map -eq 0 ]] && say "  every declared tool is mapped"

#-------------------------------------------------------------------------------
# Check two, a mapped tool nothing declares any more
#-------------------------------------------------------------------------------

#-------------------------------------------------------------------------------
# Check one and a half, a declaration that states its own origin and disagrees
#-------------------------------------------------------------------------------

# A declaration may state where its tool comes from, in the two trailing columns of a module
# manifest, because a plugin that travels to another machine has to carry that answer with it
# and cannot rely on this repository's map existing at all. So the same answer is written in
# two places on purpose, and the only thing that makes that safe is proving they agree.
#
# The origin kind is compared always. The detail is compared only for the three package manager
# origins, where it names a formula, a cask, or a tap and a difference is a real defect. For the
# rest it is a sentence a person wrote for a person, so macOS and the system are the same answer
# said twice and comparing them would report a defect that is not one.
say ""
say "==> Declared origins against the map"
stated_names=()
stated_origins=()
stated_where=()
for line in "${declared_lines[@]}"; do
    stated_origin="$(field "$line" 8)"
    [[ -z "$stated_origin" ]] && continue
    stated_names+=("$(field "$line" 2)")
    stated_origins+=("$stated_origin|$(field "$line" 9)")
    stated_where+=("$(field "$line" 1)/$(field "$line" 6)")
done

origin_conflicts=0
i=0
while [[ $i -lt ${#stated_names[@]} ]]; do
    name="${stated_names[$i]}"
    origin="${stated_origins[$i]%%|*}"
    detail="${stated_origins[$i]#*|}"
    where="${stated_where[$i]}"
    map_record="$(records "$MAP" | awk -F'|' -v n="$name" '$1 == n { print; exit }')"
    if [[ -n "$map_record" ]]; then
        map_origin="$(field "$map_record" 2)"
        map_value="$(field "$map_record" 3)"
        if [[ "$origin" != "$map_origin" ]]; then
            err "$where states $name comes from $origin but DEPENDENCIES.map says $map_origin, and one of the two is wrong"
            origin_conflicts=$((origin_conflicts + 1))
        elif [[ "$origin" == "brew" || "$origin" == "cask" || "$origin" == "tap" ]] \
            && [[ "$detail" != "$map_value" ]]; then
            err "$where states $name is $origin $detail but DEPENDENCIES.map says $map_value"
            origin_conflicts=$((origin_conflicts + 1))
        fi
    fi
    # And against every other declaration of the same tool, since two plugins needing one tool
    # each state its origin and nothing else would notice them drifting apart.
    j=$((i + 1))
    while [[ $j -lt ${#stated_names[@]} ]]; do
        if [[ "${stated_names[$j]}" == "$name" ]]; then
            other_origin="${stated_origins[$j]%%|*}"
            other_detail="${stated_origins[$j]#*|}"
            if [[ "$other_origin" != "$origin" ]]; then
                err "${stated_where[$j]} states $name comes from $other_origin but $where says $origin"
                origin_conflicts=$((origin_conflicts + 1))
            elif [[ "$origin" == "brew" || "$origin" == "cask" || "$origin" == "tap" ]] \
                && [[ "$other_detail" != "$detail" ]]; then
                err "${stated_where[$j]} states $name is $origin $other_detail but $where says $detail"
                origin_conflicts=$((origin_conflicts + 1))
            fi
        fi
        j=$((j + 1))
    done
    i=$((i + 1))
done
if [[ ${#stated_names[@]} -eq 0 ]]; then
    say "  no declaration states an origin of its own"
elif [[ $origin_conflicts -eq 0 ]]; then
    say "  every stated origin agrees with the map and with every other statement of it"
fi

#-------------------------------------------------------------------------------
# Check two, a mapped tool nothing declares any more
#-------------------------------------------------------------------------------

say ""
say "==> Mapped tools nothing declares"
orphans=0
for name in ${mapped_names[@]+"${mapped_names[@]}"}; do
    if ! has "$name" "${declared_names[@]}"; then
        err "$name is in DEPENDENCIES.map but no module declares it, remove the mapping or the tool"
        orphans=$((orphans + 1))
    fi
done
[[ $orphans -eq 0 ]] && say "  no orphaned mappings"

#-------------------------------------------------------------------------------
# Check three, Brewfile drift in both directions
#-------------------------------------------------------------------------------

say ""
say "==> Brewfile agreement"
brew_needed=()
cask_needed=()
tap_needed=()
while IFS= read -r record; do
    [[ -z "$record" ]] && continue
    name="$(field "$record" 1)"
    origin="$(field "$record" 2)"
    detail="$(field "$record" 3)"
    has "$name" "${declared_names[@]}" || continue
    case "$origin" in
        brew) has "$detail" ${brew_needed[@]+"${brew_needed[@]}"} || brew_needed+=("$detail") ;;
        cask) has "$detail" ${cask_needed[@]+"${cask_needed[@]}"} || cask_needed+=("$detail") ;;
        tap)  has "$detail" ${tap_needed[@]+"${tap_needed[@]}"}  || tap_needed+=("$detail") ;;
    esac
done < <(records "$MAP")

brewfile_has() {
    local kind="$1" name="$2"
    grep -qE "^[[:space:]]*${kind}[[:space:]]+\"${name//\//\\/}\"" "$BREWFILE" 2>/dev/null
}

drift=0
for f in ${brew_needed[@]+"${brew_needed[@]}"}; do
    brewfile_has brew "$f" || { err "the Brewfile has no brew \"$f\", which a declared tool needs"; drift=$((drift + 1)); }
done
for c in ${cask_needed[@]+"${cask_needed[@]}"}; do
    brewfile_has cask "$c" || { err "the Brewfile has no cask \"$c\", which a declared tool needs"; drift=$((drift + 1)); }
done
for t in ${tap_needed[@]+"${tap_needed[@]}"}; do
    brewfile_has brew "$t" || { err "the Brewfile has no brew \"$t\", which a declared tool needs"; drift=$((drift + 1)); }
done
[[ $drift -eq 0 ]] && say "  every mapped formula, cask, and tap has a Brewfile line"

# The other direction is a warning rather than an error, and it names what it finds. The
# Brewfile is also a person's package list, so an entry nothing declares is not automatically a
# defect, it may simply be wanted on this machine. Naming them is what makes the difference
# visible, since a bare count reads as noise and gets ignored.
unclaimed_names=()
while IFS= read -r line; do
    detail="$(echo "$line" | sed -E 's/^[[:space:]]*(brew|cask)[[:space:]]+"([^"]+)".*/\2/')"
    [[ -z "$detail" ]] && continue
    if ! has "$detail" ${brew_needed[@]+"${brew_needed[@]}"} ${cask_needed[@]+"${cask_needed[@]}"} ${tap_needed[@]+"${tap_needed[@]}"}; then
        unclaimed_names+=("$detail")
    fi
done < <(grep -E '^[[:space:]]*(brew|cask)[[:space:]]+"' "$BREWFILE" 2>/dev/null)
if [[ ${#unclaimed_names[@]} -gt 0 ]]; then
    warn "the Brewfile installs $(IFS=', '; echo "${unclaimed_names[*]}"), which nothing declares, so either something should declare it or the Brewfile should drop it"
fi

#-------------------------------------------------------------------------------
# Check four, code reaching around a module's declared door
#-------------------------------------------------------------------------------

say ""
say "==> Declared doors respected"
bypass=0
reached=0

# A module's resolver is the one place allowed to probe, and it says so by carrying the
# dependency-resolver-door marker. Skipping marked files is what keeps this check module
# agnostic, since the alternative would be naming a spoon here and this layer must not know
# any module's internals.
is_door() { grep -q 'dependency-resolver-door' "$1" 2>/dev/null; }

while IFS= read -r hit; do
    [[ -z "$hit" ]] && continue
    path="${hit%%:*}"
    is_door "$path" && continue
    ignored "$path" && continue
    # A hardcoded package manager prefix is always a bypass, since a resolved path is what
    # the door hands out and that path differs between Apple Silicon and Intel machines.
    locator="$(echo "$hit" | grep -oE '/(opt/homebrew|usr/local)/bin/[A-Za-z0-9._-]+' | head -1)"
    err "${path#"$ROOT"/} hardcodes $locator, name the tool and let PATH or a resolver find it"
    bypass=$((bypass + 1))
    # Matched anywhere in the line rather than only inside quotes, because a default such as
    # ${MULLVAD:-/usr/local/bin/mullvad} is the same leak and an earlier quote anchored version
    # of this pattern walked straight past one. Every configuration language here is covered,
    # not just the scripted ones, since a path in a conf file is no better.
done < <(mdj_scan '/(opt/homebrew|usr/local)/bin/[A-Za-z0-9._-]+' ':(glob)dotfiles/**/*.lua' \
    ':(glob)dotfiles/**/*.sh' ':(glob)dotfiles/**/*.conf' ':(glob)dotfiles/**/lfrc' ':(glob)dotfiles/**/.zshrc*')

while IFS= read -r hit; do
    [[ -z "$hit" ]] && continue
    path="${hit%%:*}"
    is_door "$path" && continue
    ignored "$path" && continue
    err "${path#"$ROOT"/} probes for a tool with command -v, which is its module's door's job"
    bypass=$((bypass + 1))
done < <(mdj_scan 'hs\.execute\("command -v' ':(glob)dotfiles/**/*.lua')

# Every tool a module actually runs, against what it declares. This is the check the two above
# were reaching for and kept missing, because a line that runs a tool looks like ordinary code
# and names no prefix and no installer. It found nine sites the first time it ran, three of them
# tools nothing in this repository had ever declared, which means the layer that guarantees a
# tool is present had never heard of them.
#
# The command word is taken from the call and reduced to a tool name, so this knows no module
# and no tool and asks two questions in order of how much they matter.
#
# An UNDECLARED tool is an error. Nothing above can guarantee it, nothing says what breaks
# without it, and it is invisible to the map and the Brewfile, which is the whole failure this
# layer exists to prevent.
#
# A declared tool reached at its own fixed path rather than through the door is a warning. It is
# a real discipline break, and worth naming, but a path under /usr/bin is the same on every
# machine, so unlike a Homebrew prefix it costs correctness nowhere. It costs the console line an
# absent tool would otherwise produce.
#
# A declared tool of kind path invoked as a bare word is an error again, because that resolves
# against whatever PATH the process happens to carry, and Hammerspoon's own carries none of the
# places a package manager installs into.
#
# What this cannot see, stated rather than left for somebody to discover. A call whose first
# argument is a variable is invisible, and that is the correct shape anyway, since a resolved path
# arrives in one. A call split across lines is invisible, because grep works a line at a time. And
# where two calls share one line only the last is read, since the pattern is greedy. The first two
# are acceptable, the third is a genuine hole and the reason it stays is that no line in this tree
# has two calls on it today. If one appears, this check goes quiet about the first of them.
while IFS= read -r hit; do
    [[ -z "$hit" ]] && continue
    path="${hit%%:*}"
    is_door "$path" && continue
    ignored "$path" && continue
    content="${hit#*:}"; content="${content#*:}"
    # A commented out call is not an invocation. Without this, an example in a comment is reported
    # as a defect, and a check that cries wolf gets ignored on the day it is right.
    [[ "$(printf '%s' "$content" | sed -E 's/^[[:space:]]+//')" == --* ]] && continue
    invoked="$(printf '%s' "$hit" | sed -E 's/.*(hs\.execute|hs\.task\.new)\("([^" ]+).*/\2/')"
    [[ -z "$invoked" || "$invoked" == "$hit" ]] && continue
    tool="${invoked##*/}"
    kind=""
    for line in "${declared_lines[@]}"; do
        if [[ "$(field "$line" 2)" == "$tool" ]]; then kind="$(field "$line" 3)"; break; fi
    done
    if [[ -z "$kind" ]]; then
        err "${path#"$ROOT"/} runs $tool, which no module declares, so nothing above knows it is needed"
        bypass=$((bypass + 1))
    elif [[ "$invoked" == /* ]]; then
        warn "${path#"$ROOT"/} runs $tool at its fixed path rather than asking the door for it"
        reached=$((reached + 1))
    elif [[ "$kind" == "path" ]]; then
        err "${path#"$ROOT"/} runs $tool as a bare word, which resolves against a PATH that holds no package manager prefix"
        bypass=$((bypass + 1))
    else
        warn "${path#"$ROOT"/} runs $tool by name rather than asking the door for it"
        reached=$((reached + 1))
    fi
done < <(mdj_scan '(hs\.execute|hs\.task\.new)\("[^"]' ':(glob)dotfiles/**/*.lua')

# A module naming an install command is the leak this whole split exists to prevent, and it is
# worse than a hardcoded path because it also duplicates an answer this layer already holds
# exactly once, so the two drift apart in silence. Two real ones hid here for a long time, a
# spoon offering to copy a brew line and a generator script telling you to run one, and neither
# earlier check saw either. Both were help text rather than logic, which is why this matches
# every file type under dotfiles. A comment or a subtitle is the same duplicated answer as code.
#
# Only an install verb is matched. `brew --prefix` is a location read rather than an install,
# and two modules legitimately use it to find a file inside a package whose prefix they must
# not know, which tmux/AGENTS.md records.
#
# The verb has to begin a word, or a line that merely reports success reads as an instruction.
# src/install-homebrew.sh ends with "Homebrew installed successfully", where brew installed
# sits inside Homebrew and matched a pattern with no left edge on it.
INSTALL_VERB='(^|[^[:alnum:]])((brew|port) (install|tap )|npm install -g|pip3? install)'
while IFS= read -r hit; do
    [[ -z "$hit" ]] && continue
    path="${hit%%:*}"
    ignored "$path" && continue
    content="${hit#*:}"; content="${content#*:}"
    # A backtick span is how prose names a command instead of telling anyone to run it, which
    # is what lets a module's own AGENTS.md explain this rule by quoting it. Strip every span
    # and retest, so a mention passes and a bare instruction does not. Filtering here rather
    # than in the pattern keeps the pattern one readable list of verbs, and BSD grep has no
    # lookbehind to express it anyway.
    printf '%s' "$content" | sed 's/`[^`]*`//g' | grep -qE "$INSTALL_VERB" || continue
    err "${path#"$ROOT"/} names an install command, only DEPENDENCIES.map and the Brewfile may"
    bypass=$((bypass + 1))
done < <(mdj_scan "$INSTALL_VERB" dotfiles src | grep -v "^$SELF:")
[[ $bypass -eq 0 && $reached -eq 0 ]] && say "  no code reaches around a declared door"
[[ $bypass -eq 0 && $reached -gt 0 ]] && say "  every tool that is run is declared, and $reached of those runs reach around the door"

#-------------------------------------------------------------------------------
# Check five, a plugin reaching for the spoon that hosts it
#-------------------------------------------------------------------------------

# The one seam allowed to name Olm.spoon, since the boundary this check polices is that folder.
# Named once here so the rest of this script stays free of a hardcoded module path.
#
# There used to be a core kind of dependency, and two checks here that reconciled it, a plugin
# declaring a capability from its host spoon's own lib so the composition root would hand it
# over. That kind is retired. It policed plugins reaching into lib back when they were separate
# spoons that could not legitimately see each other, and everything is one bundled spoon now
# where a lib module arrives by injection through a plugin's own configure. So a capability is
# internal structure rather than a dependency, and the map above no longer answers for one.
#
# What survives is the boundary itself, which is the half that was never about installation. No
# file under the plugins folder may reference spoon.Olm at all. A plugin takes what it needs
# through its own configure and never reaches around that door, whatever the name involved.
OLM_SPOON="$DOTFILES/hammerspoon/.hammerspoon/Spoons/Olm.spoon"

say ""
say "==> The plugin boundary"
door_leak=0
while IFS= read -r hit; do
    [[ -z "$hit" ]] && continue
    path="${hit%%:*}"
    rest="${hit#*:}"
    lineno="${rest%%:*}"
    err "${path#"$ROOT"/} line $lineno reaches for spoon.Olm directly, a plugin takes what it needs through its own configure and never opens that door itself"
    door_leak=$((door_leak + 1))
done < <(mdj_scan 'spoon\.Olm\b' "${OLM_SPOON#"$ROOT"/}/plugins")
[[ $door_leak -eq 0 ]] && say "  no plugin file reaches for spoon.Olm on its own"

#-------------------------------------------------------------------------------
# Check six, is each declared tool actually here. A warning, not an error
#-------------------------------------------------------------------------------

say ""
say "==> Present on this machine"
absent=0
for line in "${declared_lines[@]}"; do
    module="$(field "$line" 1)"
    module_off "$module" && continue
    name="$(field "$line" 2)"
    kind="$(field "$line" 3)"
    locator="$(field "$line" 4)"
    policy="$(field "$line" 5)"
    consumer="$(field "$line" 6)"
    ok=1
    case "$kind" in
        # Answered in its own section below, by the module that declared it, since nothing
        # at this layer can read a permission and no module may be known by name here.
        grant)  continue ;;
        path)   command -v "$locator" >/dev/null 2>&1 || ok=0 ;;
        system) [[ -x "$locator" ]] || ok=0 ;;
        app)    [[ -n "$(mdfind -count "kMDItemCFBundleIdentifier == '$locator'" 2>/dev/null | grep -v '^0$')" ]] || ok=0 ;;
        manual) [[ -e "${locator/#\~/$HOME}" ]] || ok=0 ;;
        # A package that ships files rather than a command on PATH, so a configuration loads it
        # by path from wherever the package manager put it. Its prefix differs by machine, and a
        # module must not know it, so presence is proven here by asking the package manager the
        # map names. The locator stays in the manifest to document which file is loaded.
        package)
            detail="$(map_detail "$name")"
            if [[ -z "$detail" ]]; then ok=0; else brew_has "$(map_origin "$name")" "$detail" || ok=0; fi
            ;;
        *)      err "$name in $module declares unknown kind '$kind'" ;;
    esac
    if [[ $ok -eq 0 ]]; then
        if [[ "$(map_origin "$name")" == "manual" ]]; then
            warn "$name is not here yet, $module/$consumer runs without it ($policy), $(map_detail "$name")"
        else
            warn "$name is not installed, $module/$consumer runs without it ($policy)"
        fi
        absent=$((absent + 1))
    fi
done
[[ $absent -eq 0 ]] && say "  every declared tool is installed"

#-------------------------------------------------------------------------------
# Check six and a half, the grants no script can give. A warning, not an error
#-------------------------------------------------------------------------------

# A permission is a dependency like any other, and until now it was the one category this
# layer described in prose and never checked. It cannot be probed from here, for a reason
# worth stating rather than rediscovering. macOS reports a permission for the process that
# asks, so a check run from a setup script answers about the terminal it runs in, and would
# say granted on a machine where the application in question is refused. A check that lies is
# worse than no check.
#
# So this delegates, the same way manifest regeneration already does. A module that declares a
# grant ships a grants-probe at its own root, found by name rather than by this layer knowing
# any module, handed the locator the declaration carries, and answering one word. Adding a
# module with grants of its own needs no change here.
#
# The vocabulary is three words. granted needs nothing. notDetermined can still become granted
# by asking. denied cannot, since macOS remembers a refusal forever and never asks again, so
# the only route left is the pane. A prober may draw finer distinctions for its own surface,
# BrowserTabs separates an application that is not running from one that does not exist, but
# what reaches this layer is one of the three.
#
# Every outcome is a warning, never an error, because a grant is a fact about this machine and
# the same repository on another machine answers differently. What IS an error is a repository
# defect, a declared grant whose module ships nothing to answer for it, a locator the module
# does not recognise, or a word outside the vocabulary.
#
# The pane to open is not this layer's to know either. It comes from DEPENDENCIES.map, which is
# where every other "where does this come from" answer already lives.

say ""
say "==> Grants a person has to give"
grants_declared=0
grants_open=0
# A grant that could not be answered, for any reason, is counted apart from one that answered
# no. Without this the closing line below reads "every declared grant is given" after an error,
# which is a reassurance rather than a check, the same distinction the manifest refresh above
# already draws when a module could not be regenerated.
grants_unanswered=0
for line in "${declared_lines[@]}"; do
    kind="$(field "$line" 3)"
    [[ "$kind" == "grant" ]] || continue
    module="$(field "$line" 1)"
    module_off "$module" && continue
    grants_declared=$((grants_declared + 1))
    name="$(field "$line" 2)"
    locator="$(field "$line" 4)"
    policy="$(field "$line" 5)"
    consumer="$(field "$line" 6)"

    prober="$DOTFILES/$module/grants-probe"
    [[ -x "$prober" ]] || prober="$ROOT/$module/grants-probe"
    if [[ ! -x "$prober" ]]; then
        err "$module declares the grant $name but ships no grants-probe to answer for it"
        grants_unanswered=$((grants_unanswered + 1))
        continue
    fi

    complaint="$(mktemp)"
    state="$("$prober" "$locator" 2>"$complaint")"
    status=$?
    case "$status" in
        0) ;;
        "$CANNOT_RUN_HERE")
            warn "$name could not be read on this machine, so whether $module has it is unknown"
            while IFS= read -r detail_line; do say "         $detail_line"; done <"$complaint"
            rm -f "$complaint"
            grants_unanswered=$((grants_unanswered + 1))
            continue
            ;;
        *)
            err "$module/grants-probe does not understand the locator '$locator' that $name declares"
            while IFS= read -r detail_line; do say "         $detail_line"; done <"$complaint"
            rm -f "$complaint"
            grants_unanswered=$((grants_unanswered + 1))
            continue
            ;;
    esac
    rm -f "$complaint"

    case "$state" in
        granted) ;;
        notDetermined)
            warn "$name has not been given, $module/$consumer needs it ($policy), $(map_detail "$name")"
            grants_open=$((grants_open + 1))
            ;;
        denied)
            warn "$name was refused, and macOS never asks twice, so the only way back is $(map_detail "$name")"
            grants_open=$((grants_open + 1))
            ;;
        *)
            err "$module/grants-probe answered '$state' for $name, which is not granted, notDetermined, or denied"
            grants_unanswered=$((grants_unanswered + 1))
            ;;
    esac
done
if [[ $grants_declared -eq 0 ]]; then
    say "  nothing declares a grant"
elif [[ $grants_open -eq 0 && $grants_unanswered -eq 0 ]]; then
    say "  every declared grant is given"
fi

# Every grant row in the map carries the address of its pane in a fourth field, which
# src/setup-grants.sh opens for a person, and no other row has one. Errors, since a missing or
# malformed address is the same on every machine. Whether macOS still has the pane at that
# address is not something a check can learn without opening it, so the shape is what is proven,
# and decisions/setup-grants.md records which addresses were opened and on which macOS.
say ""
say "==> Grant panes in the map"
pane_gaps=0
while IFS= read -r record; do
    [[ -z "$record" ]] && continue
    name="$(field "$record" 1)"
    origin="$(field "$record" 2)"
    fields="$(awk -F'|' '{ print NF }' <<< "$record")"
    pane=""
    [[ $fields -ge 4 ]] && pane="$(field "$record" 4)"
    if [[ "$origin" == grant ]]; then
        if [[ -z "$pane" ]]; then
            err "$name is a grant in DEPENDENCIES.map with no pane address in a fourth field, so the grants step cannot open where it is given"
            pane_gaps=$((pane_gaps + 1))
        elif [[ ! "$pane" =~ ^x-apple\.systempreferences:[A-Za-z0-9.-]+(\?[A-Za-z0-9_]+)?$ ]]; then
            err "$name has the pane address '$pane' in DEPENDENCIES.map, which is not an x-apple.systempreferences address"
            pane_gaps=$((pane_gaps + 1))
        fi
    elif [[ $fields -ge 4 ]]; then
        err "$name is a $origin row in DEPENDENCIES.map with a fourth field, which only a grant row has"
        pane_gaps=$((pane_gaps + 1))
    fi
done < <(records "$MAP")
[[ $pane_gaps -eq 0 ]] && say "  every grant row names the pane that gives it"

#-------------------------------------------------------------------------------
# Check seven, a closed set option handed a bare string instead of a named value
#-------------------------------------------------------------------------------

say ""
say "==> Named values assigned by reference"

# The option keys a module owns as a closed set, placement and align on CanvasPanel,
# each published by its owner as a table whose member value is its own name. A bare string
# is an error because the two then drift, a typo becomes a panel on the wrong side, and
# nothing anywhere says so, which is the same reasoning the install command check already
# rests on.
#
# The list is named by hand and stays short. A check that guessed which options are closed
# would flag work this rule was never meant to reach, and a noisy check gets ignored, which
# is worse than none. A future set joins this list when the module that owns it publishes
# one, and not before, since a watched key with no named value to offer would report a
# defect and give the reader nowhere to go. fieldMode left this list in the chooser stage
# close out sweep, the module that owned its set, Chooser.fieldModes, having been deleted
# along with it, so a watched key with no owning set to answer for it does not linger here.
named_keys=(placement align)

# The sets these keys name are published by CanvasPanel, so the rule reaches only the
# module that owns them. Read repository wide it fires on any config format that happens
# to spell a key the same way, which is how it first read herdr's plugin manifest, where
# placement is herdr's own closed set, the file is TOML with no way to name a value, and
# herdr rejects a wrong one when the plugin is linked. A consumer that validates its own
# input is not the drift this rule was written for.
named_scope="$DOTFILES/hammerspoon"

named_bad=0
for key in "${named_keys[@]}"; do
    while IFS= read -r hit; do
        [[ -z "$hit" ]] && continue
        path="${hit%%:*}"
        ignored "$path" && continue
        rest="${hit#*:}"
        lineno="${rest%%:*}"
        content="${rest#*:}"
        value="$(printf '%s' "$content" | grep -oE "\b${key}[[:space:]]*=[[:space:]]*[\"'][^\"']*[\"']" \
            | head -1 | sed -E "s/^${key}[[:space:]]*=[[:space:]]*//")"
        err "${path#"$ROOT"/} line $lineno gives $key the bare string $value, hand it the owning module's named value"
        named_bad=$((named_bad + 1))
    done < <(mdj_scan "\b${key}[[:space:]]*=[[:space:]]*[\"']" "${named_scope#"$ROOT"/}")
done
[[ $named_bad -eq 0 ]] && say "  every named value is assigned by reference"

#-------------------------------------------------------------------------------
# Check eight, the decisions record keeps its shape
#-------------------------------------------------------------------------------

say ""
say "==> Decisions record"

# decisions/ is the one place a rejected approach or a corrected belief is written down, and
# its value is that a reader can trust every file to have the same four parts and to be
# reachable from the index. A file missing from the index is never read, a file without a
# Rejected section cannot stop a regression, and both are repository defects the same on every
# machine, so they are errors. The contract itself is in decisions/README.md.
decisions_dir="$ROOT/decisions"
decisions_index="$decisions_dir/README.md"
decisions_bad=0
if [[ -d "$decisions_dir" ]]; then
    for file in "$decisions_dir"/*.md; do
        name="$(basename "$file" .md)"
        [[ "$name" == "README" ]] && continue
        if ! grep -qF "]($name.md)" "$decisions_index"; then
            err "decisions/$name.md is not listed in decisions/README.md"
            decisions_bad=$((decisions_bad + 1))
        fi
        for part in "^Status\. " "^## Now$" "^## Rejected$" "^## Log$"; do
            if ! grep -qE "$part" "$file"; then
                err "decisions/$name.md is missing the part matching $part"
                decisions_bad=$((decisions_bad + 1))
            fi
        done
        while IFS= read -r heading; do
            if ! [[ "$heading" =~ ^###\ [0-9]{4}-[0-9]{2}-[0-9]{2} ]]; then
                err "decisions/$name.md log entry does not start with a date, $heading"
                decisions_bad=$((decisions_bad + 1))
            fi
        done < <(sed -n '/^## Log$/,$p' "$file" | grep -E '^### ')
    done
    while IFS= read -r linked; do
        if [[ ! -f "$decisions_dir/$linked" ]]; then
            err "decisions/README.md lists $linked, which does not exist"
            decisions_bad=$((decisions_bad + 1))
        fi
    done < <(grep -oE '\]\([a-z0-9-]+\.md\)' "$decisions_index" | tr -d '()]')
fi
[[ $decisions_bad -eq 0 ]] && say "  every decision file is indexed and carries its four parts"

#-------------------------------------------------------------------------------
# Check eight and a half, machines/ names only pieces it has a default for
#-------------------------------------------------------------------------------

say ""
say "==> Machine profiles"
if machine_gaps="$("$SCRIPT_DIR/machine.sh" check)"; then
    say "  every machine row names a known piece and every machine directory a valid name, $("$SCRIPT_DIR/machine.sh" name) is $("$SCRIPT_DIR/machine.sh" listed && echo listed || echo on the defaults)"
else
    while IFS= read -r gap; do err "machines, $gap"; done <<< "$machine_gaps"
fi

#-------------------------------------------------------------------------------
# Check nine, the config a tool runs with is the config this repository links
#-------------------------------------------------------------------------------

say ""
say "==> Runtimes a module embeds"

# A module whose running config embeds a language runtime can run the offline checks of that
# config on a different version of it, and a check run on the wrong version proves less than it
# looks. Lua 5.4 refuses a function with more than 200 locals and 5.5 accepts it, so a change
# passed every offline gate and then failed to load. The fix is that the checks run the version
# the module embeds, and what this section guards is the other half, that the mise catalog has
# a row for it.
#
# It names no module and no runtime. A module that embeds one ships a runtime-probe at its
# package root, found by name here, which prints one line per runtime, the runtime's mise tool
# name and then its major and minor version, and exits 0, or exits 2 when this machine cannot
# answer. For each line the catalog must hold a row whose mise tool is that runtime and whose
# version is that major and minor. A missing or different row is an error, since the catalog is
# the same on every machine, and a probe that cannot answer is a warning, since it is a fact
# about one machine. Any other exit from a probe is a repository defect.
runtimes_bad=0
runtimes_seen=0
while IFS= read -r prober; do
    module="$(basename "$(dirname "$prober")")"
    module_off "$module" && continue
    complaint="$(mktemp)"
    embedded="$("$prober" 2>"$complaint")"
    status=$?
    case "$status" in
        0) ;;
        "$CANNOT_RUN_HERE")
            warn "$module could not report the runtimes it embeds on this machine"
            while IFS= read -r detail_line; do say "         $detail_line"; done <"$complaint"
            rm -f "$complaint"
            runtimes_bad=$((runtimes_bad + 1))
            continue
            ;;
        *)
            err "$module/runtime-probe exited $status, which is outside its contract"
            while IFS= read -r detail_line; do say "         $detail_line"; done <"$complaint"
            rm -f "$complaint"
            runtimes_bad=$((runtimes_bad + 1))
            continue
            ;;
    esac
    rm -f "$complaint"
    while read -r runtime version; do
        [[ -z "$runtime" ]] && continue
        runtimes_seen=$((runtimes_seen + 1))
        rows="$(awk -F'|' -v t="$runtime" '
            { sub(/#.*/, "") }
            NF < 4 { next }
            { for (i = 1; i <= 3; i++) gsub(/^[ \t]+|[ \t]+$/, "", $i) }
            $2 == t { print $1 " " $3 }
        ' "$ROOT/dotfiles/mise/TOOLS")"
        if ! awk -v v="$version" '$2 == v { found = 1 } END { exit !found }' <<< "$rows"; then
            have="no row for $runtime"
            [[ -n "$rows" ]] && have="rows $(tr '\n' ',' <<< "$rows" | sed 's/,$//; s/ /@/g; s/,/, /g')"
            err "$module embeds $runtime $version, and dotfiles/mise/TOOLS has $have, so its offline checks cannot run on the version it runs. Add a row for $runtime $version"
            runtimes_bad=$((runtimes_bad + 1))
        fi
    done <<< "$embedded"
done < <(find "$DOTFILES" -maxdepth 2 -name runtime-probe -type f | sort)

for repo_only in runtime-probe; do
    while IFS= read -r file; do
        package="$(dirname "$file")"
        if ! grep -qx "$repo_only" "$package/.stow-local-ignore" 2>/dev/null; then
            err "$(basename "$package")/$repo_only is not listed in its .stow-local-ignore, so stow would link it into the home directory"
            runtimes_bad=$((runtimes_bad + 1))
        fi
    done < <(find "$DOTFILES" -maxdepth 2 -name "$repo_only" -type f | sort)
done
if [[ $runtimes_seen -eq 0 && $runtimes_bad -eq 0 ]]; then
    say "  no module embeds a runtime"
elif [[ $runtimes_bad -eq 0 ]]; then
    say "  every embedded runtime has a row in the mise catalog"
fi

say ""
say "==> Config the running tools actually use"

# A linked config can be exactly right and still lose, when the tool also reads a file stow
# cannot see and that file sets the same key later. Two questions answer it, and neither names
# a module. A module lists the paths it knows about in SHADOW-PATHS, and the stow step reports
# every one present here, since it owns that scan and the list of what is stowed. A module that
# can ask its tool for the settings it resolved ships a config-probe at its package root, which
# prints one line per setting that lost and exits 0, or exits 2 when this machine cannot
# answer. The probe is the stronger of the two, since it catches an override from anywhere.
#
# Both are warnings, since a leftover file is a fact about this machine. What is an error is a
# repository defect, a probe that breaks its contract, or one of these repo only files missing
# from its package's .stow-local-ignore, which would link it into the home directory.
shadow_bad=0
while IFS= read -r shadow; do
    [[ -z "$shadow" ]] && continue
    module="${shadow%% | *}"
    rest="${shadow#* | }"
    path="${rest%% | *}"
    warn "~/$path sits where it can override the $module config, src/setup-stow-dotfiles.sh moves it after asking"
    shadow_bad=$((shadow_bad + 1))
done < <("$SCRIPT_DIR/setup-stow-dotfiles.sh" --shadows 2>/dev/null)

while IFS= read -r prober; do
    module="$(basename "$(dirname "$prober")")"
    complaint="$(mktemp)"
    lost="$("$prober" 2>"$complaint")"
    status=$?
    case "$status" in
        0)
            while IFS= read -r setting; do
                [[ -z "$setting" ]] && continue
                warn "$module runs with $setting, something outside the stowed file overrides it"
                shadow_bad=$((shadow_bad + 1))
            done <<< "$lost"
            ;;
        "$CANNOT_RUN_HERE")
            warn "$module could not report the config it runs with on this machine"
            while IFS= read -r detail_line; do say "         $detail_line"; done <"$complaint"
            shadow_bad=$((shadow_bad + 1))
            ;;
        *)
            err "$module/config-probe exited $status, which is outside its contract"
            while IFS= read -r detail_line; do say "         $detail_line"; done <"$complaint"
            shadow_bad=$((shadow_bad + 1))
            ;;
    esac
    rm -f "$complaint"
done < <(find "$DOTFILES" -maxdepth 2 -name config-probe -type f | sort)

for repo_only in NO-FOLD SHADOW-PATHS config-probe; do
    while IFS= read -r file; do
        package="$(dirname "$file")"
        if ! grep -qx "$repo_only" "$package/.stow-local-ignore" 2>/dev/null; then
            err "$(basename "$package")/$repo_only is not listed in its .stow-local-ignore, so stow would link it into the home directory"
            shadow_bad=$((shadow_bad + 1))
        fi
    done < <(find "$DOTFILES" -maxdepth 2 -name "$repo_only" -type f | sort)
done
[[ $shadow_bad -eq 0 ]] && say "  every tool that can be asked runs with the linked config"

#-------------------------------------------------------------------------------

say ""
if [[ $errors -gt 0 ]]; then
    say "Dependency check failed, $errors error(s) and $warnings warning(s)."
    say "Errors are repository defects and are the same on every machine. Warnings are only"
    say "about this machine and are safe to leave."
    exit 1
fi
say "Dependency check passed, $warnings warning(s)."
exit 0
