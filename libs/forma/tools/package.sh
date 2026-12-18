#!/bin/sh
# Copy a standalone source distribution to a new directory, excluding
# optional families at packaging time. No source checkout is modified.
set -eu
profile=${1:?expected core, forms or full}
target=${2:?expected new destination}
case "$profile" in core|forms|full) ;; *) exit 2 ;; esac
case "$target" in /*) ;; *) target="$PWD/$target" ;; esac
cd "$(dirname "$0")/.."
mkdir "$target"
printf '%s\n' '-- Load the selected standalone Forma distribution.' "return require(\"forma.profile\")(\"$profile\")" > "$target/forma.lua"
find forma -type f -name '*.lua' -print | while IFS= read -r file; do
    case "$profile/$file" in
        core/forma/prefabs/*|forms/forma/prefabs/*) continue ;;
        core/forma/standard/controls/*|core/forma/standard/editing/*) continue ;;
        core/forma/standard/input/scroll*|core/forma/standard/input/touch.lua) continue ;;
        core/forma/standard/playback/*|forms/forma/standard/playback/*) continue ;;
    esac
    mkdir -p "$target/$(dirname "$file")"
    cp "$file" "$target/$file"
done
