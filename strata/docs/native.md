# Embed Strata in C

[Documentation](README.md) / Native host · [Public header](../include/strata.h) · [Instruction reference](api.md#instructions)

This example declares a field called `score` and a command called `Increment`, then prints the new score. Both names and the scoring rule belong to the sample program. It runs entirely through the C API. You need CMake, a C compiler and a C++17 compiler to build the library. LuaJIT is optional.

## Build the library

From the Strata directory, build the library and run the two native tests. For a library-only build, set `-DBUILD_TESTING=OFF` and omit the test command.

```sh
cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build -R '^c_(contract|catalog)$' --output-on-failure
```

If Strata is a subdirectory of your CMake project, link your executable with `target_link_libraries(my_host PRIVATE strata)`. The target supplies the public include directory.

## Play one command

Save this as `counter.c` in the Strata directory.

```c
/* Give player 1 a score and verify one turn through the native host API. */
#include "strata.h"
#include <stdio.h>

static int define_counter(st_game *game) {
    const st_code steps[] = {
        {"actor", 0, 0, 0},
        {"actor", 0, 0, 0}, {"get", "score", 0, 0},
        {"int", 0, 0, 1}, {"add", 0, 0, 0},
        {"set", "score", 0, 0},
        {"actor", 0, 0, 0}, {"get", "score", 0, 0},
        {"return", 0, 0, 0}
    };
    return st_entity(game, 1)
        && st_field(game, "score", "int", 0)
        && st_declare(game, "command", "Increment", "", "int")
        && st_program(game, "body", "Increment", "Increment",
                      steps, sizeof steps / sizeof *steps);
}

int main(void) {
    st_game *game = st_create();
    st_session *session = NULL;
    int32_t score = 0;
    if (game && define_counter(game)) session = st_open(game);
    if (!session) {
        fprintf(stderr, "%s\n", st_error());
        if (game) st_destroy(game);
        return 1;
    }
    st_destroy(game);

    int accepted = st_submit(session, st_revision(session), 1,
                             "Increment", NULL, 0, &score);
    if (accepted) printf("Score: %d\n", (int)score);
    else fprintf(stderr, "%s\n", st_error());
    st_close(session);
    return accepted && score == 1 ? 0 : 1;
}
```

For a typical macOS or Linux build, compile and run it from the same directory.

```sh
cc -std=c99 -Iinclude counter.c -Lbuild -lstrata -Wl,-rpath,"$PWD/build" -o build/counter
./build/counter
```

Expect `Score: 1`. If you change the initial score, update the check in the final line too.

## Follow the data

1. **Describe the game.** Register an entity, a field with default value zero and a command with no parameters that returns an integer. Declare all signatures before adding bodies so calls can be checked.
2. **Read the program as a stack.** The first `actor` leaves the destination on the stack. The second supplies the owner for `get`. After `add`, the stack contains the destination and new score. `set` consumes both. The final read supplies the return value.
3. **Open a match.** Each session owns a frozen catalog. Destroying the game builder is safe after opening. Close each session, including forks and restored sessions, with `st_close`.
4. **Submit an input.** The expected revision protects the player's decision. For delayed input, pass the revision the player saw. Here the call status indicates acceptance and the output parameter carries the score.

## Handle a game with choices

Use `st_try_submit` and `st_try_answer` when you need a structured verdict. A zero call status indicates failure. Read `st_error()` and any [diagnostics](decisions.md#trusted-diagnostics) immediately on the same thread. On success inspect `st_verdict.status` before using the result.

| Verdict | Host response |
| --- | --- |
| `ST_ALLOWED` | Read the result and refresh the match. |
| `ST_WAITING` | The input was accepted. Use `st_pending` for the chooser and retain the offer's ID and revision for the answer. |
| `ST_VETOED` | The intervention stopped a legal action. A live submission retains the intervention and advances the revision. A probe has no side effects. |
| `ST_BLOCKED` | The rule declined the proposal. Use the reason for trusted feedback. The revision stays unchanged. |

Use `st_recent` to merge the newest entries from selected occurrence indexes. Supply a nonempty array of definition names, an inclusive event handle and an output buffer. The function writes up to capacity in chronological order and returns the full matching count through the total pointer. Use zero capacity with a null buffer to count. Duplicate names count once. The opening handle selects an empty history.

Copy any journal strings you need to keep before advancing or closing the session. Keep handles and raw history inside the trusted host. See [host calls](api.md#host-calls) for save, restore and replay, and [the native contract test](../tests/contract.c) for a command with arguments.
