#!/bin/bash
set -uo pipefail

# Turn the one palette this repository declares into every tool's own theme file, and
# refuse to let any of those files drift from it.
#
# This is the composition root for colour, the same shape check-dependencies.sh is for
# tools. It reads theme/active.toml for which palette paints each half and whether the
# machine follows the system or is held, resolves every role in theme/VOCABULARY to a hex
# value for each half, then finds every theme-emit under dotfiles by name, hands each one its
# own map already resolved, and lets it write its own files. It knows no tool by name, so a
# new tool joins by adding a map and an emitter at its package root and nothing changes here.
#
# What it enforces, each as an error, because each is a repository defect and the same on
# every machine. A palette that does not answer a required role. A role that points at a
# colour the palette does not define. A map that names anything but a role. A hex value
# anywhere outside theme/palettes. And a generated file that came out different from what is
# on disk, which is reported exactly the way a stale DEPENDENCIES is, regenerated and named,
# so the person reviews it and commits it and the next run is clean.
#
# It has no dependency beyond bash and awk on purpose. The system Python on a fresh Mac is
# 3.9 and cannot read TOML, and every other reader is something Homebrew would have to
# install first, so a palette that needed one would be the one thing on the machine that
# could not be checked before setup had run. The subset of TOML this reads is small and is
# written down in theme/AGENTS.md, and the reader refuses a line outside it rather than
# guessing.
#
# Exit codes. 0 clean, 1 at least one error.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
THEME="$ROOT/theme"
DOTFILES="$ROOT/dotfiles"
VOCABULARY="$THEME/VOCABULARY"
# Scans read only the files git lists, src/lib/scan.sh has why.
# shellcheck source=lib/scan.sh
source "$SCRIPT_DIR/lib/scan.sh"
ACTIVE="$THEME/active.toml"
PALETTES="$THEME/palettes"

errors=0
warnings=0

say()  { printf '%s\n' "$1"; }
err()  { printf '  ERROR  %s\n' "$1"; errors=$((errors + 1)); }
warn() { printf '  WARN   %s\n' "$1"; warnings=$((warnings + 1)); }

# A generator says which of two things went wrong by its exit status, the same convention the
# dependency collectors use. 2 means it cannot run on this machine, a warning. Any other
# nonzero means what it was given is wrong, an error.
CANNOT_RUN_HERE=2

#-------------------------------------------------------------------------------
# Reading the files
#-------------------------------------------------------------------------------

# The TOML subset, flattened to one record per line, section TAB key TAB raw value. A
# comment is a hash preceded by the start of the line or by whitespace and not inside quotes,
# which matters because every colour in these files is a quoted string starting with a hash.
# Anything the subset does not cover is reported with its line number and the read fails,
# since a reader that guesses at a line it does not understand is how a colour goes missing
# without anyone being told.
toml_records() {
    awk '
        # A comma inside quotes inside an inline table. The field reader splits a table on
        # commas and rejoins only the halves of an array, so a quoted value holding one would
        # be cut in two and read wrong with nothing said. The subset stops here instead.
        function quoted_comma(v,    i, c, q) {
            q = 0
            for (i = 1; i <= length(v); i++) {
                c = substr(v, i, 1)
                if (c == "\"") q = !q
                else if (c == "," && q) return 1
            }
            return 0
        }
        {
            # Strip a trailing comment, respecting quotes.
            line = $0; out = ""; inq = 0
            for (i = 1; i <= length(line); i++) {
                c = substr(line, i, 1)
                if (c == "\"") inq = !inq
                if (c == "#" && !inq && (i == 1 || substr(line, i - 1, 1) ~ /[ \t]/)) break
                out = out c
            }
            line = out
            sub(/^[ \t]+/, "", line); sub(/[ \t]+$/, "", line)
            if (line == "") next
            if (line ~ /^\[[A-Za-z0-9_.-]+\]$/) {
                section = substr(line, 2, length(line) - 2)
                next
            }
            why = ""
            if (line !~ /^[A-Za-z0-9_.-]+[ \t]*=[ \t]*.+$/) {
                why = "not a key = value line"
            } else {
                key = line; sub(/[ \t]*=.*$/, "", key)
                val = line; sub(/^[^=]*=[ \t]*/, "", val)
                # An inline table may not hold another one. That is the edge of the subset and
                # the thing the field reader cannot read, so it is refused here rather than misread there.
                if (val ~ /^\{.*\}$/ && val ~ /^\{.*\{/) {
                    why = "a nested inline table, which is outside the subset"
                } else if (val ~ /^\{.*\}$/ && quoted_comma(val)) {
                    why = "a quoted value inside an inline table holds a comma, which is outside the subset"
                } else if (val ~ /^"[^"]*"$/ || val ~ /^-?[0-9]+(\.[0-9]+)?$/ || val ~ /^\{.*\}$/ || val ~ /^[A-Za-z0-9_-]+$/) {
                    printf("%s\t%s\t%s\n", section, key, val)
                    next
                } else {
                    why = "a value outside the subset, quoted string, number, bare name, or inline table"
                }
            }
            printf("line %d, %s: %s\n", NR, why, $0) > "/dev/stderr"
            bad = 1
        }
        END { if (bad) exit 1 }
    ' "$1"
}

# One raw value out of a records stream, by section and key. Empty when absent.
lookup() {
    awk -F'\t' -v s="$2" -v k="$3" '$1 == s && $2 == k { print $3; exit }' "$1"
}

# A quoted string with its quotes removed, or the bare value as it was.
unquote() {
    local v="$1"
    v="${v#\"}"; v="${v%\"}"
    printf '%s' "$v"
}

#-------------------------------------------------------------------------------
# Resolving a half
#-------------------------------------------------------------------------------

# Every role in the vocabulary as role TAB hex, for one palette and one half. A role is
# answered under [roles.<half>] first and [roles] second, by a colour name or by a rule over
# colour names. Errors are named with the palette and the role so the fix is one line away.
#
# It is one awk pass. The palette's records are loaded into a lookup once and every role is
# answered from it, with the arithmetic in the same program. The first version spawned awk
# for every lookup, every field of every rule and every blend, three hundred and forty
# processes for four tools and growing with each one. The output is byte identical to that
# version, proved by diffing --show and every generated file across the change.
resolve_half() {
    local records="$1" palette="$2" half="$3" out="$4"
    local complaint; complaint="$(mktemp)"
    awk -v palette="$palette" -v half="$half" '
        # A quoted string with its quotes removed, or the bare value as it was.
        function unquote(v) { sub(/^"/, "", v); sub(/"$/, "", v); return v }

        # One field out of an inline table, { color = "purple", alpha = 0.14 }, by key. Arrays
        # come back as their items separated by spaces, so ["gray", "white"] reads as gray white.
        function field(tbl, k,    s, n, parts, i, cur, o, c, m, items, f, name, v) {
            s = tbl
            sub(/^\{[ \t]*/, "", s); sub(/[ \t]*\}$/, "", s)
            # Split on commas, then rejoin any array an inner comma cut in half.
            n = split(s, parts, ",")
            cur = ""; m = 0
            for (i = 1; i <= n; i++) {
                cur = (cur == "" ? parts[i] : cur "," parts[i])
                o = gsub(/\[/, "[", cur); c = gsub(/\]/, "]", cur)
                if (o == c) { items[++m] = cur; cur = "" }
            }
            for (i = 1; i <= m; i++) {
                f = items[i]; sub(/^[ \t]+/, "", f); sub(/[ \t]+$/, "", f)
                name = f; sub(/[ \t]*=.*$/, "", name)
                if (name != k) continue
                v = f; sub(/^[^=]*=[ \t]*/, "", v)
                gsub(/[\[\]"]/, "", v); gsub(/,[ \t]*/, " ", v)
                return v
            }
            return ""
        }

        # BSD awk has no strtonum, so a hex pair is read by position in the digit string.
        function ch(h, i,    d, hi, lo) {
            d = "0123456789abcdef"
            hi = index(d, substr(h, i, 1)) - 1
            lo = index(d, substr(h, i + 1, 1)) - 1
            return hi * 16 + lo
        }

        # a*top + (1-a)*under, per channel, which is compositing and is also mixing. Every
        # rule below is this one line with different arguments, which is why alpha and mix
        # are one thing.
        function blend(top, under, a,    t, u) {
            t = substr(top, 2); u = substr(under, 2)
            return sprintf("#%02x%02x%02x",
                int(a * ch(t, 1) + (1 - a) * ch(u, 1) + 0.5),
                int(a * ch(t, 3) + (1 - a) * ch(u, 3) + 0.5),
                int(a * ch(t, 5) + (1 - a) * ch(u, 5) + 0.5))
        }

        function fail(msg) { print msg > "/dev/stderr" }

        # The palette, one record per line, section TAB key TAB value, the first one wins.
        FILENAME == ARGV[1] {
            split($0, r, "\t")
            if (!((r[1] "\t" r[2]) in rec)) rec[r[1] "\t" r[2]] = r[3]
            next
        }

        # The vocabulary, role and policy, resolved in the order it lists them.
        {
            if ($1 == "" || $1 ~ /^#/) next
            role = $1; policy = $2
            raw = rec["roles." half "\t" role]
            if (raw == "") raw = rec["roles\t" role]
            if (raw == "") {
                if (policy == "required") fail(palette " does not answer the required role " role)
                next
            }
            if (raw ~ /^\{/) {
                # darken and lighten are tested before alpha, because all three name a color
                # and only the first two carry their own amount. Tested the other way round, a
                # darken rule was read as alpha with no amount, and the branch was never reached.
                if (field(raw, "darken") != "" || field(raw, "lighten") != "") {
                    colour = field(raw, "color")
                    under = unquote(rec["colors." half "\t" colour])
                    if (under == "") { fail(palette ", role " role " names a colour " colour " that [colors." half "] does not define"); next }
                    if (field(raw, "darken") != "") hex = blend("#000000", under, field(raw, "darken") + 0)
                    else hex = blend("#ffffff", under, field(raw, "lighten") + 0)
                } else if (field(raw, "color") != "") {
                    colour = field(raw, "color")
                    amount = field(raw, "alpha")
                    top = unquote(rec["colors." half "\t" colour])
                    under = res["background"]
                    if (top == "") { fail(palette ", role " role " names a colour " colour " that [colors." half "] does not define"); next }
                    if (under == "") { fail(palette ", role " role " uses alpha but background is not resolved before it, list background earlier in the vocabulary"); next }
                    if (amount == "") { fail(palette ", role " role " names a colour and no alpha, darken or lighten amount"); next }
                    hex = blend(top, under, amount + 0)
                } else if (field(raw, "mix") != "") {
                    split(field(raw, "mix"), ab, " ")
                    a = ab[1]; b = ab[2]
                    amount = field(raw, "amount")
                    top = unquote(rec["colors." half "\t" b])
                    under = unquote(rec["colors." half "\t" a])
                    if (top == "" || under == "") { fail(palette ", role " role " mixes " a " and " b " and [colors." half "] does not define both"); next }
                    hex = blend(top, under, amount + 0)
                } else {
                    fail(palette ", role " role " is a rule this reader does not know, it knows color with alpha, mix with amount, and darken or lighten")
                    next
                }
            } else {
                colour = unquote(raw)
                hex = unquote(rec["colors." half "\t" colour])
                if (hex == "") { fail(palette ", role " role " points at " colour ", which [colors." half "] does not define"); next }
            }
            if (hex !~ /^#[0-9a-f]{6}$/) { fail(palette ", role " role " resolved to " hex ", which is not a six digit hex"); next }
            print role "\t" hex
            res[role] = hex
        }
    ' "$records" "$VOCABULARY" >"$out" 2>"$complaint"
    local line
    while IFS= read -r line; do err "$line"; done <"$complaint"
    rm -f "$complaint"
}

#-------------------------------------------------------------------------------
# The active selection
#-------------------------------------------------------------------------------

say "==> Reading the palette"
[[ -f "$VOCABULARY" ]] || { err "theme/VOCABULARY is missing"; exit 1; }
[[ -f "$ACTIVE" ]]     || { err "theme/active.toml is missing"; exit 1; }

active="$(mktemp)"
if ! toml_records "$ACTIVE" >"$active" 2>"$active.err"; then
    err "theme/active.toml has a line outside the subset this reader accepts"
    while IFS= read -r line; do say "         $line"; done <"$active.err"
    exit 1
fi
mode="$(unquote "$(lookup "$active" "" mode)")"
dark_name="$(unquote "$(lookup "$active" "" dark)")"
light_name="$(unquote "$(lookup "$active" "" light)")"
[[ -z "$mode" ]] && mode=system
case "$mode" in
    system|dark|light) ;;
    *) err "theme/active.toml, mode is $mode and must be system, dark or light"; exit 1 ;;
esac
[[ -z "$dark_name" ]]  && { err "theme/active.toml names no dark palette"; exit 1; }
[[ -z "$light_name" ]] && { err "theme/active.toml names no light palette"; exit 1; }

# mode is resolved here and nowhere else. Held to one half, both outputs are written from that
# palette's that half, so every tool keeps asking which half it is on and both answers agree.
case "$mode" in
    system) dark_src="$dark_name:dark";  light_src="$light_name:light" ;;
    dark)   dark_src="$dark_name:dark";  light_src="$dark_name:dark"   ;;
    light)  dark_src="$light_name:light"; light_src="$light_name:light" ;;
esac
say "  mode $mode, dark half from $dark_src, light half from $light_src"

load_palette() {
    local name="$1" out="$2"
    local file="$PALETTES/$name.toml"
    [[ -f "$file" ]] || { err "theme/active.toml names the palette $name and theme/palettes/$name.toml does not exist"; return 1; }
    if ! toml_records "$file" >"$out" 2>"$out.err"; then
        err "theme/palettes/$name.toml has a line outside the subset this reader accepts"
        while IFS= read -r line; do say "         $line"; done <"$out.err"
        return 1
    fi
    # The one place a hex value may live. Every colour under [colors.*] must be one, and
    # nothing else in the file may be, which keeps a rule from smuggling a literal in.
    local line
    while IFS= read -r line; do err "$line"; done < <(awk -F'\t' -v p="$name" '
        $1 ~ /^colors\./ && $3 !~ /^"#[0-9a-f]{6}"$/ { printf("theme/palettes/%s.toml, [%s] %s is %s, and a colour must be a lowercase six digit hex\n", p, $1, $2, $3) }
        $1 !~ /^colors\./ && $3 ~ /#[0-9a-fA-F]{3,6}/ { printf("theme/palettes/%s.toml, [%s] %s carries a hex value, and only [colors.*] may\n", p, $1, $2) }
    ' "$out")
    return 0
}

dark_pal="$(mktemp)"; light_pal="$(mktemp)"
load_palette "${dark_src%%:*}" "$dark_pal"   || exit 1
load_palette "${light_src%%:*}" "$light_pal" || exit 1

dark_roles="$(mktemp)"; light_roles="$(mktemp)"
resolve_half "$dark_pal"  "${dark_src%%:*}"  "${dark_src##*:}"  "$dark_roles"
resolve_half "$light_pal" "${light_src%%:*}" "${light_src##*:}" "$light_roles"
[[ $errors -gt 0 ]] && { say "Theme check failed, $errors error(s) reading the palette."; exit 1; }
say "  $(wc -l <"$dark_roles" | tr -d ' ') roles resolved for each half"

# --show prints what every role resolved to and stops, which is the answer to "what is
# primary right now" without reading a palette file and doing the arithmetic by hand.
if [[ "${1:-}" == "--show" ]]; then
    say ""
    printf '  %-12s %-9s %-9s\n' role dark light
    awk -F'\t' -v lf="$light_roles" '
        BEGIN { while ((getline line < lf) > 0) { split(line, f, "\t"); if (!(f[1] in light)) light[f[1]] = f[2] } }
        { printf("  %-12s %-9s %-9s\n", $1, $2, light[$1]) }
    ' "$dark_roles"
    rm -f "$generated" "$active" "$active.err" "$dark_pal" "$dark_pal.err" "$light_pal" "$light_pal.err" "$dark_roles" "$light_roles"
    exit 0
fi

#-------------------------------------------------------------------------------
# Every tool that paints
#-------------------------------------------------------------------------------

# A tool's map read once, into one record per line, and checked before either half resolves
# from it. A key written twice in one section is an error rather than a silent pick, since
# which one won would depend on sort order. The check covers every section in one pass, so a
# duplicate is reported once rather than once per half, and a duplicate under the section of
# a half a held mode is not reading is still reported, where the per half check skipped it.
read_map() {
    local map="$1" rec="$2" pkg="$3"
    if ! toml_records "$map" >"$rec" 2>"$rec.err"; then
        err "$pkg/theme-map has a line outside the subset this reader accepts"
        while IFS= read -r line; do say "         $line"; done <"$rec.err"
        return 1
    fi
    local dup
    dup="$(awk -F'\t' '{ c[$1 "\t" $2]++ } END { for (k in c) if (c[k] > 1) { split(k, p, "\t"); print p[2] " under [" (p[1] == "" ? "top level" : p[1]) "]" } }' "$rec" | sort)"
    if [[ -n "$dup" ]]; then
        while IFS= read -r line; do err "$pkg/theme-map, $line is written twice"; done <<<"$dup"
        return 1
    fi
    return 0
}

# A tool's map resolved to its own keys, key TAB hex, for one half. A map names roles and
# nothing else, and a key under [dark] or [light] answers only that half, overriding the same
# key at top level the way [roles.light] overrides [roles] in a palette. The map may not
# carry a hex, a colour name, or anything that is not a role in the vocabulary, and each of
# those is named with the file and the key.
resolve_map() {
    local rec="$1" half="$2" roles="$3" out="$4" pkg="$5"
    : >"$out"
    # The half's own section over the top level, sorted, then every key answered from the
    # resolved roles in one pass, for the same reason resolve_half is one pass. The sort sits
    # between the two so the order a key reaches the emitter in is decided by the key alone.
    local complaint; complaint="$(mktemp)"
    awk -F'\t' -v h="$half" '$1 == h { v[$2] = $3; seen[$2] = 1 } $1 == "" && !seen[$2] { v[$2] = $3 } END { for (k in v) print k "\t" v[k] }' "$rec" \
        | sort \
        | awk -F'\t' -v pkg="$pkg" '
            function unquote(v) { sub(/^"/, "", v); sub(/"$/, "", v); return v }
            function fail(msg) { print msg > "/dev/stderr" }
            # The resolved roles, role TAB hex, the first one wins.
            FILENAME == ARGV[1] { if (!($1 in roles)) roles[$1] = $2; next }
            # The vocabulary, where a role is the first word of a line that goes on to say more.
            FILENAME == ARGV[2] { if (match($0, /^[^ \t#][^ \t]*[ \t]/)) vocab[substr($0, 1, RLENGTH - 1)] = 1; next }
            # The map, key TAB value, on stdin.
            {
                key = $1; role = unquote($2)
                if (role ~ /^#/) { fail(pkg "/theme-map, " key " is a hex value, and a map may only name a role"); next }
                # none is the one word that is not a role. It asks for no colour at all, so the
                # background of the terminal shows through, and each emitter writes it in the
                # syntax of its tool. No palette answers it, since there is nothing to answer.
                if (role == "none") { print key "\tnone"; next }
                hex = roles[role]
                if (hex == "") {
                    if (role in vocab) fail(pkg "/theme-map, " key " names the role " role ", which the active palette does not answer")
                    else fail(pkg "/theme-map, " key " names " role ", which is not a role in theme/VOCABULARY")
                    next
                }
                print key "\t" hex
            }
        ' "$roles" "$VOCABULARY" - >"$out" 2>"$complaint"
    local line
    while IFS= read -r line; do err "$line"; done <"$complaint"
    rm -f "$complaint"
}

# The map, the emitter and an exemption are repo only, read by this script and by nothing a
# tool loads, so each has to be in its package's .stow-local-ignore or stow carries it into
# the home directory. That step was a line in theme/AGENTS.md and nothing checked it.
say "==> Theme files kept out of the home directory"
kept=0
while IFS= read -r f; do
    pkg_dir="$(dirname "$f")"; name="$(basename "$f")"; pkg="$(basename "$pkg_dir")"
    if [[ ! -f "$pkg_dir/.stow-local-ignore" ]] || ! grep -qx "$name" "$pkg_dir/.stow-local-ignore"; then
        err "$pkg/$name is repo only and $pkg/.stow-local-ignore does not list it, so stow would carry it into the home directory"
    else
        kept=$((kept + 1))
    fi
done < <(find "$DOTFILES" -maxdepth 2 \( -name theme-map -o -name theme-emit -o -name theme-exempt \) \( -type f -o -type l \) | sort)
[[ $kept -gt 0 ]] && say "  $kept file(s) listed in their package's .stow-local-ignore"

say "==> Writing every tool's theme"
# Every file an emitter owns, by absolute path, so the hex scan below knows a generated file
# by its emitter listing it and not only by its banner. JSON has no comment, so a JSON file
# can carry no banner, and the Herdr app's theme schema refuses any field it does not know.
generated="$(mktemp)"
stale=0
unchecked=0
failed=0
count=0
while IFS= read -r emit; do
    pkg_dir="$(dirname "$emit")"
    pkg="$(basename "$pkg_dir")"
    map="$pkg_dir/theme-map"
    count=$((count + 1))
    [[ -f "$map" ]] || { err "$pkg has a theme-emit and no theme-map beside it"; continue; }
    [[ -f "$pkg_dir/theme-exempt" ]] && err "$pkg has a theme-emit and a theme-exempt, and a package painted from the palette cannot also say it is not"
    [[ -x "$emit" ]] || { err "$pkg/theme-emit is not executable"; continue; }

    # The map's [dark] or [light] section follows the half the palette was read from, not the
    # slot being written. On a held mode both outputs come from one half, and a light slot
    # written from the dark palette has to read the dark section too, or ANSI black lands on
    # the ink because the map's light section said so. Found by holding the mode and
    # diffing the two Ghostty files, which should have been identical and were not.
    mrec="$(mktemp)"
    if ! read_map "$map" "$mrec" "$pkg"; then
        rm -f "$mrec" "$mrec.err"; continue
    fi
    dmap="$(mktemp)"; lmap="$(mktemp)"
    resolve_map "$mrec" "${dark_src##*:}"  "$dark_roles"  "$dmap" "$pkg"
    resolve_map "$mrec" "${light_src##*:}" "$light_roles" "$lmap" "$pkg"
    rm -f "$mrec" "$mrec.err"

    # The emitter lists what it owns, the files are snapshotted, it writes, and any file that
    # came out different is stale, exactly how a regenerated DEPENDENCIES is reported.
    owned="$("$emit" --list 2>/dev/null)"
    [[ -z "$owned" ]] && { err "$pkg/theme-emit --list names no files"; rm -f "$dmap" "$lmap"; continue; }
    while IFS= read -r f; do printf '%s\n' "$pkg_dir/$f"; done <<<"$owned" >>"$generated"
    snap="$(mktemp -d)"
    i=0
    while IFS= read -r f; do
        i=$((i + 1)); [[ -f "$pkg_dir/$f" ]] && cp "$pkg_dir/$f" "$snap/$i"
    done <<<"$owned"

    complaint="$(mktemp)"
    (cd "$pkg_dir" && ./theme-emit "$dmap" "$lmap" "$mode") >/dev/null 2>"$complaint"
    status=$?
    if [[ $status -eq $CANNOT_RUN_HERE ]]; then
        warn "$pkg, its theme could not be regenerated on this machine, so a stale one would not be caught here"
        while IFS= read -r line; do say "         $line"; done <"$complaint"
        unchecked=$((unchecked + 1))
    elif [[ $status -ne 0 ]]; then
        err "$pkg, its theme-emit failed"
        failed=$((failed + 1))
        while IFS= read -r line; do say "         $line"; done <"$complaint"
    else
        i=0
        while IFS= read -r f; do
            i=$((i + 1))
            if [[ ! -f "$pkg_dir/$f" ]]; then
                err "$pkg/theme-emit lists $f and did not write it"
            elif [[ -f "$snap/$i" ]] && ! cmp -s "$snap/$i" "$pkg_dir/$f"; then
                err "$pkg, $f was stale and has been regenerated, review and commit it"
                stale=$((stale + 1))
            elif [[ ! -f "$snap/$i" ]]; then
                err "$pkg, $f is new and has been generated, review and commit it"
                stale=$((stale + 1))
            fi
            # The banner may sit anywhere in the file rather than in its first lines, because an
            # emitter that owns only a region of a hand written file, herdr's, puts the warning
            # at the region, which is where a person editing it would look. A file written whole
            # still opens with it.
            # A JSON file is the one exception, since JSON has no comment to carry the banner,
            # so its emitter carries the warning instead and the listing is what marks it.
            if [[ "$f" != *.json ]] && ! grep -q "Generated by theme-emit" "$pkg_dir/$f"; then
                err "$pkg, $f does not carry the generated banner, so nothing warns a person off editing it"
            fi
        done <<<"$owned"
    fi
    rm -rf "$snap" "$dmap" "$lmap" "$complaint"
done < <(find "$DOTFILES" -maxdepth 2 -name theme-emit -type f | sort)
[[ $count -eq 0 ]] && warn "no theme-emit found under dotfiles, so no tool is painted from the palette yet"
[[ $stale -eq 0 && $unchecked -eq 0 && $failed -eq 0 && $count -gt 0 ]] && say "  every generated theme is current, $count tool(s)"

#-------------------------------------------------------------------------------
# Hex outside the palette
#-------------------------------------------------------------------------------

# A hex colour anywhere under dotfiles is a second owner of a value the palette already
# holds, which is the drift this whole layer exists to end. Every file is read, not only the
# maps and the emitters, because a hand copy sits in a tool's own config or a script, never
# in a map. The generated files carry hex on purpose and are exempt by their banner, which
# also exempts the hand written part of a file an emitter owns only in part. A file is
# reported once, with how many it carries and where the first one is, since a whole hand
# written theme is one finding rather than thirty.
#
# Two declarations exempt a file, both found by name and neither a list kept here. A package
# that is not painted from the palette says so once, in a theme-exempt file at its root beside
# its DEPENDENCIES, which is where a package already speaks for itself, and the file's whole
# content is the reason. A single file whose colours belong to someone else, brand colours or
# a palette for another medium, carries a line reading theme-exempt, a comma, and the reason.
# Every exemption is printed on every run with its reason so none leaves view, and one with
# no reason is an error, since an exemption with no reason is a hex value with no owner.
say "==> Hex values outside the palette"
leaks=0
exempted=0
declared_pkgs=" "
while IFS=$'\t' read -r path n first; do
    rel="${path#"$ROOT"/}"
    pkg="${rel#dotfiles/}"; pkg="${pkg%%/*}"
    if [[ "$rel" == dotfiles/* && -f "$DOTFILES/$pkg/theme-exempt" ]]; then
        [[ "$declared_pkgs" == *" $pkg "* ]] && continue
        declared_pkgs="$declared_pkgs$pkg "
        reason="$(tr -s '[:space:]' ' ' <"$DOTFILES/$pkg/theme-exempt" | sed -e 's/^ //' -e 's/ $//')"
        if [[ -z "$reason" ]]; then
            err "$pkg/theme-exempt gives no reason, and an exemption with no reason is a hex value with no owner"
        else
            say "  exempt $pkg, $reason"
            exempted=$((exempted + 1))
        fi
        continue
    fi
    # The bracket expressions below name the POSIX space class rather than a backslash t,
    # because BSD sed reads that pair inside brackets as two literal characters and stripped
    # the t of every reason ending in one.
    if grep -q 'theme-exempt' "$path"; then
        reason="$(grep -m1 'theme-exempt' "$path" | sed -e 's/^.*theme-exempt[[:space:]]*,\{0,1\}[[:space:]]*//' -e 's/[[:space:]]*-->[[:space:]]*$//' -e 's/[[:space:]]*\*\/[[:space:]]*$//' -e 's/",\{0,1\}[[:space:]]*$//' -e 's/[[:space:]]*$//')"
        if [[ -z "$reason" ]]; then
            err "$rel carries $n hex value(s) and a theme-exempt line with no reason, and an exemption with no reason is a hex value with no owner"
        else
            say "  exempt $rel, $reason"
            exempted=$((exempted + 1))
        fi
        continue
    fi
    err "$rel carries $n hex value(s), the first at line $first, and only theme/palettes may"
    leaks=$((leaks + 1))
done < <(mdj_scan '#[0-9a-fA-F]{6}\b' dotfiles theme/active.toml theme/VOCABULARY \
    | awk -F: '{ if (!($1 in n)) { order[++k] = $1; first[$1] = $2 } n[$1]++ } END { for (i = 1; i <= k; i++) printf("%s\t%d\t%d\n", order[i], n[order[i]], first[order[i]]) }' \
    | while IFS=$'\t' read -r path n first; do grep -qxF "$path" "$generated" || grep -q "Generated by theme-emit" "$path" || printf '%s\t%s\t%s\n' "$path" "$n" "$first"; done \
    | sort)
if [[ $leaks -eq 0 ]]; then
    if [[ $exempted -eq 0 ]]; then say "  none"; else say "  none beyond the $exempted declared above"; fi
fi

rm -f "$active" "$active.err" "$dark_pal" "$dark_pal.err" "$light_pal" "$light_pal.err" "$dark_roles" "$light_roles"

say ""
if [[ $errors -gt 0 ]]; then
    say "Theme check failed, $errors error(s), $warnings warning(s)."
    exit 1
fi
say "Theme check passed, $warnings warning(s)."
exit 0
