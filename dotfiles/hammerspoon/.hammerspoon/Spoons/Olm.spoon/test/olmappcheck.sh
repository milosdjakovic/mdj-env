#!/bin/bash
#
# Checks Olm.app's own rules that need no list on screen, the cycle, the Olm Settings share and the
# application scan. It builds olm-app-check from app/ with the swift inside the command line tools, as
# test/olmfixtures.sh builds its program, and runs it. It touches no running app and takes no lock.
# Exit 2 when this machine has no command line tools.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
tools="/Library/Developer/CommandLineTools"
if [ ! -x "$tools/usr/bin/swift" ]; then
  echo "olmappcheck: no command line tools here, skipped"
  exit 2
fi
scratch="$HOME/.olm/cache/olmapp-package"
mkdir -p "$scratch"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT
if ! (cd "$here/../app" && SDKROOT="$tools/SDKs/MacOSX.sdk" DEVELOPER_DIR="$tools" "$tools/usr/bin/swift" build --build-system native \
  --scratch-path "$scratch" --product olm-app-check) >"$out" 2>&1; then
  grep -E 'error' "$out" | head -20
  echo "olmappcheck, the build FAILED"
  exit 1
fi
"$scratch/debug/olm-app-check"
