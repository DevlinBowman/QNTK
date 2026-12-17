#!/bin/sh
# Keep the example's original shortcuts while using the shared SDK launcher.
set -eu
cd "$(dirname "$0")"
case "${1:-}" in
    "") exec ../../bin/qntk run ;;
    --test) exec ../../bin/qntk test ;;
    *) echo "Usage: $0 [--test]" >&2; exit 2 ;;
esac
