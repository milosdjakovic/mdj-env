#!/bin/bash
set -e

# Install packages from Brewfile via Homebrew

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BREWFILE="$SCRIPT_DIR/../Brewfile"

if [[ ! -f "$BREWFILE" ]]; then
    echo "Error: Brewfile not found at $BREWFILE"
    exit 1
fi

# The Brewfile asks src/machine.sh which optional pieces this machine takes, and Homebrew hides
# every variable but its own from it, so the machine name goes across under Homebrew's prefix.
export HOMEBREW_MDJ_MACHINE="$("$SCRIPT_DIR/machine.sh" name)"

# Present, not newest.
#
# This step's guarantee is that everything the Brewfile declares is on the machine, and that is
# the whole of it. Moving something already present to a newer version is a different job, and
# it is one a person chooses rather than one a setup run performs on the way past.
#
# The two were the same command until a cask upgrade wanted a password. The machine had the
# declared thing, so the guarantee was already met, and the run still aborted and left fourteen
# later steps unrun over a version bump none of them cared about. The same argument settled the
# Neovim bootstrap, where updating every plugin was a side effect of setting a machine up and
# is now a deliberate act performed on purpose and recorded.
#
# So upgrading is its own act, taken when it is the thing being done, and
# decisions/homebrew-upgrades.md has the reasoning.

# An app Homebrew did not install is left exactly where it is.
#
# brew bundle installs every cask with --adopt and offers no way to turn that off. Adopting
# claims an app already in /Applications as part of the install, and when a later part of the
# same install fails, Homebrew's rollback removes everything the install claimed, the adopted
# app included. So a cask that asks for a password nobody can type deleted a Docker.app it
# had never installed, on the second run of this script, with no copy in the Trash. The app was
# already present, which is all this step promises, so such a cask is skipped rather than
# adopted, and a rerun can never remove something it did not put there.
# shellcheck source=lib/backup.sh
source "$SCRIPT_DIR/lib/backup.sh"
# shellcheck source=lib/brew.sh
source "$SCRIPT_DIR/lib/brew.sh"

# Homebrew owned by another account is borrowed for this step and returned when it ends, unless
# setup.sh already holds the loan for the whole run. decisions/homebrew-owner.md has it.
mdj_brew_borrow || { echo "Error: Homebrew belongs to another account and could not be borrowed"; exit 1; }
trap mdj_brew_return EXIT

# Every Brewfile cask Homebrew has not installed whose app already sits in an app directory,
# one per line as the token, a tab, and the app. Without jq the artifacts cannot be read, so
# every cask not yet installed is held back with an empty app, until a later run once the
# Brewfile has put jq on the machine. Holding back is safe, adopting blind is not.
unmanaged_casks() {
    local wanted installed missing
    wanted="$(brew bundle list --cask --file="$BREWFILE" 2>/dev/null)"
    installed="$(brew list --cask -1 2>/dev/null)"
    missing="$(comm -23 <(sort <<< "$wanted") <(sort <<< "$installed") | grep . || true)"
    [[ -n "$missing" ]] || return 0

    if ! command -v jq > /dev/null 2>&1; then
        sed 's/$/\t/' <<< "$missing"
        return 0
    fi

    local token app
    # shellcheck disable=SC2086
    brew info --cask --json=v2 $missing |
        jq -r '.casks[] | .token as $t | .artifacts[] | .app? // empty
               | (.[1].target? // .[0]) | "\($t)\t\(split("/") | last)"' |
        while IFS=$'\t' read -r token app; do
            if [[ -e "/Applications/$app" || -e "$HOME/Applications/$app" ]]; then
                printf '%s\t%s\n' "$token" "$app"
            fi
        done
}

SKIP=""
while IFS=$'\t' read -r token app; do
    [[ -n "$token" ]] || continue
    [[ " $SKIP " == *" $token "* ]] && continue
    SKIP="${SKIP:+$SKIP }$token"
    if [[ -n "$app" ]]; then
        mdj_note "Cask $token skipped, $app is already installed but not by Homebrew, so it was left alone."
    else
        mdj_note "Cask $token held back, jq was missing so its app could not be checked. Run setup.sh again."
    fi
done <<< "$(unmanaged_casks)"

# A formula from a tap outside Homebrew's own is loaded only once the person trusts it, its tap or
# the formula, and brew bundle fails the whole run on the first one that is not. Trusting is a
# supply chain call for the person, never made here, so each such formula not installed yet is
# skipped and named in the closing notes with the command that trusts it. Trust is read from
# `brew trust --json=v1`, which only lists. A Homebrew without the command has no such guard.
untrusted_formulae() {
    local trust wanted installed
    trust="$(brew trust --json=v1 2>/dev/null)" || return 0
    command -v jq >/dev/null 2>&1 || return 0
    wanted="$(brew bundle list --formula --file="$BREWFILE" 2>/dev/null | grep '/' || true)"
    installed="$(brew list --formula --full-name -1 2>/dev/null)"
    comm -23 <(sort <<< "$wanted") <(sort <<< "$installed") | while read -r formula; do
        [[ -n "$formula" ]] || continue
        jq -e --arg f "$formula" --arg t "${formula%/*}" \
            '(.formulae | index($f)) or (.taps | index($t))' <<< "$trust" >/dev/null \
            || printf '%s\n' "$formula"
    done
}

BREW_SKIP=""
while read -r formula; do
    [[ -n "$formula" ]] || continue
    BREW_SKIP="${BREW_SKIP:+$BREW_SKIP }$formula"
    mdj_note "Formula $formula skipped, its tap ${formula%/*} is not trusted. If you want it, run \`brew trust --formula $formula\` yourself, then this step again."
done <<< "$(untrusted_formulae)"

echo "Installing packages from Brewfile..."
HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:+$HOMEBREW_BUNDLE_CASK_SKIP }$SKIP" \
HOMEBREW_BUNDLE_BREW_SKIP="${HOMEBREW_BUNDLE_BREW_SKIP:+$HOMEBREW_BUNDLE_BREW_SKIP }$BREW_SKIP" \
    brew bundle --no-upgrade --file="$BREWFILE"

echo "Packages installed successfully"
