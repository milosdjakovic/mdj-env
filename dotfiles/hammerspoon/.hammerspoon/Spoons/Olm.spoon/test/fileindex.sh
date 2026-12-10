#!/bin/bash
#
# Compiles file search's index helper the way the plugin does at load, its own source with the
# shared search's Swift copy, lib/chooser/Match.swift, the root's matchsource, so a change to either
# that would leave the helper unbuilt is a failure here rather than a list with no files. Olm.app's
# own index was checked here too until it moved to the olm repository on 2026-12-10. Exit 2 when
# this machine has no command line tools.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
tools="/Library/Developer/CommandLineTools"
if [ ! -x "$tools/usr/bin/swiftc" ]; then
  echo "fileindex: no command line tools here, skipped"
  exit 2
fi
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
if ! DEVELOPER_DIR="$tools" "$tools/usr/bin/swiftc" -sdk "$tools/SDKs/MacOSX.sdk" -O \
  "$here/../plugins/filesearch/sources/fileindex.swift" "$here/../lib/chooser/Match.swift" \
  -o "$out/fileindex" >"$out/log" 2>&1; then
  grep -E 'error' "$out/log" | head -20
  echo "fileindex, the build FAILED"
  exit 1
fi
echo "fileindex, the helper builds with the shared search"
