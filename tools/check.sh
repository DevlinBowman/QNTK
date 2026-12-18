#!/bin/sh
# Run each library from its own root. The QNTK and integration checks put
# multiple libraries on the same Lua search path.
set -eu
cd "$(dirname "$0")/.."
root="$PWD"
# Reject accidental dependencies on the SDK or globally installed siblings
# in standalone suites. Optional adapters add their own paths explicitly.
standalone_path="./?.lua;./?/init.lua"
build="${QNTK_BUILD_DIR:-$root/libs/strata/build}"
case "$build" in /*) ;; *) build="$root/$build" ;; esac

require_commands() {
    for name in "$@"; do
        command -v "$name" >/dev/null || { echo "Missing tool: $name" >&2; exit 1; }
    done
}

build_strata() {
    require_commands cmake luajit
    cmake -S libs/strata -B "$build" -DBUILD_TESTING=ON
    cmake --build "$build" --parallel 3
    case "$(uname -s)" in
        Darwin) library="$build/libstrata.dylib" ;;
        Linux) library="$build/libstrata.so" ;;
        *) echo "Use the native Strata build instructions for this platform." >&2; exit 2 ;;
    esac
}

check_strata() {
    require_commands ctest python3
    (cd "$build" && ctest -N | grep -q ': contract_mutations$') || {
        echo "Strata tests incomplete. Check LuaJIT and CMake Python discovery." >&2
        exit 1
    }
    (cd "$build" && LUA_PATH="$standalone_path" ctest -j 3 --output-on-failure)
}

check_forma() {
    (cd libs/forma && export LUA_PATH="$standalone_path" && lua tests/run.lua --examples && luajit tests/run.lua --examples)
}

check_porta() {
    cd "$root/libs/porta"
    export LUA_PATH="$standalone_path"
    for runtime in lua luajit; do
        "$runtime" tests/run.lua
    done
}

check_qntk() (
    cd qntk
    export LUA_PATH="$standalone_path"
    luajit tests/package.lua
    # Only the match fixtures need the checkout’s Courier rulebook.
    export LUA_PATH="$standalone_path;../?.lua"
    luajit tests/matches.lua "$library"
    luajit tests/decisions.lua "$library"
    luajit tests/migrations.lua "$library"
)

check_inspector() {
    require_commands lua luajit
    lua inspector/tests/motion.lua
    luajit inspector/tests/motion.lua
    lua inspector/tests/window.lua
    luajit inspector/tests/window.lua
    luajit inspector/tests/connection.lua
    (
        cd examples/relay
        LUA_PATH="$root/qntk/?.lua;$root/?.lua;./?.lua;./?/init.lua;;" luajit "$root/inspector/tests/relay.lua" "$library"
    )
    (
        cd examples/chess
        LUA_PATH="$root/inspector/launch/?.lua;$root/qntk/?.lua;$root/?.lua;./?.lua;./?/init.lua;;" \
            QNTK_STRATA="$library" luajit "$root/inspector/tests/launch.lua"
        LUA_PATH="$root/qntk/?.lua;$root/?.lua;./?.lua;./?/init.lua;;" luajit "$root/inspector/tests/chess.lua" "$library"
    )
}

check_integration() {
    (
        cd examples/relay
        LUA_PATH="../../libs/strata/?.lua;../../libs/strata/?/init.lua;./?.lua" luajit tests/damage.lua "$library"
        LUA_PATH="$root/qntk/?.lua;$root/?.lua;./?.lua;./?/init.lua;;" QNTK_STRATA="$library" luajit tests/run.lua
    )
    (
        cd examples/chess
        LUA_PATH="../../libs/strata/?.lua;../../libs/strata/?/init.lua;./?.lua" luajit tests/standalone.lua "$library"
        LUA_PATH="../../libs/strata/?.lua;../../libs/strata/?/init.lua;./?.lua" luajit tests/scout.lua "$library"
        LUA_PATH="$root/qntk/?.lua;$root/?.lua;./?.lua;./?/init.lua;;" luajit tests/scout_screen.lua "$library"
    )
    check_inspector
    (
        cd libs/porta
        luajit tests/integration/strata.lua ../strata "$library"
        luajit tests/integration/forma/controls.lua
        luajit tests/integration/forma/synchronization.lua
        luajit tests/integration/forma/recovery.lua
    )
    luajit tests/integration/continuation.lua "$library"
    check_qntk
    luajit tests/integration/outcomes.lua "$library"
    luajit tests/integration/authoring.lua "$library"
    luajit tests/integration/applications.lua "$library"
    luajit tests/integration/diagnostics.lua "$library"
    luajit tests/integration/outputs.lua "$library"
    luajit tests/integration/restrictions.lua "$library"
    luajit tests/integration/inputs.lua "$library"
    luajit tests/integration/pawn.lua "$library"
    luajit tests/integration/movers.lua "$library"
    luajit tests/integration/independent_choices.lua "$library"
    luajit tests/integration/scalars.lua "$library"
    for mode in automatic manual guard unsupported; do
        luajit tests/integration/castling.lua "$library" "$mode"
    done
    luajit tests/integration/transfer.lua "$library"
    luajit tests/integration/offsets.lua "$library"
    QNTK_STRATA="$library" luajit tools/audits/pawn.lua variant
    require_commands python3
    python3 -B tests/integration/launcher.py "$library"
    QNTK_BUILD_DIR="$build" python3 -B tools/chess_benchmark.py --test
}

case "${1:-all}" in
    qntk) build_strata; check_qntk ;;
    strata) build_strata; check_strata ;;
    forma) check_forma ;;
    porta) (check_porta) ;;
    memoria) LUA_PATH="$standalone_path" libs/memoria/tests/run.sh ;;
    inspector|developer) build_strata; check_inspector ;;
    docs) python3 -B tools/check_docs.py ;;
    integration) build_strata; LUA_PATH="$standalone_path" libs/memoria/tests/run.sh ../strata "$library"; check_integration ;;
    all)
        build_strata
        check_strata
        check_forma
        (check_porta)
        LUA_PATH="$standalone_path" libs/memoria/tests/run.sh ../strata "$library"
        check_integration
        python3 -B tools/check_docs.py
        ;;
    *) echo "Usage: $0 [qntk|strata|forma|porta|memoria|inspector|integration|docs|all]" >&2; exit 2 ;;
esac
