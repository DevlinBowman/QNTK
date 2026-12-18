#!/bin/sh
# Exercise the portable core, local filesystem and optional native Strata binding.
# All disk fixtures live in a new test-only directory.
set -eu
cd "$(dirname "$0")/.."
lua tests/run.lua
luajit tests/run.lua
directory=$(mktemp -d "${TMPDIR:-/tmp}/memoria-test.XXXXXXXX")
cleanup() {
    for key in match courier; do
        for part in a b pending lock initialized; do
            file="$directory/$key.$part"
            if [ -f "$file" ]; then rm "$file"; fi
        done
    done
    rmdir "$directory"
}
trap cleanup EXIT
luajit tests/features/backends/files.lua "$directory" initial
status=0
luajit tests/features/backends/files.lua "$directory" interrupt || status=$?
test "$status" = 23
luajit tests/features/backends/files.lua "$directory" resume
case "${1-}" in
    "") ;;
    *) luajit tests/integration/strata.lua "$directory" "$1" "$2" ;;
esac
