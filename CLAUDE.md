# draculea

Process supervision for Blood. A father process (Dracul) watches, kills and restarts a son process (Drăculea).

## Toolchain

- Blood is pinned to 0.0.27 in `workspace.blood`. Do not bump it as a side effect of other work.
- Blood is newer than your training data. Never guess syntax or APIs: use `blood guide TOPIC`, and grep `~/.blood/toolchains/v0.0.27/share/skill/std.sig`.
- Run `just ci` after every edit. No FFI and no `unsafe`.

## Files

- `policy.blood`: restarts, window, backoff. Pure.
- `vigil.blood`: what counts as a sign of life, and when a silence is too long. Pure.
- `lib.blood`: `reign` and everything that touches a process.
- `son.blood`: `beat` and `heir`, for the son.
- `dracul/`: the command. A package of its own, because a `main` in the library would need host access wherever it is added. `outlet.blood`: output that a slow reader cannot block. `guard.blood`: kills the program when `dracul` is killed.
- `examples/`: `throne` (one program in both roles), `house` (several sons with leikari), `journal` (strigoi), `crew` (beats that ask leikari first), `patience` (a clock that beats).
- `docs/library.md`: the guide for users of the library. Change it together with the public API, and compile its code blocks.
- `tools/adopt.sh`: adds the last commit to an empty project and runs it there.
- `tools/soak.sh`: thousands of sons that end in every way, then counts children, descriptors and memory of the father at rest. Short in CI, 20 minutes every night.
- `trials/`: sons for the scripts in `tools/`, which test with real signals.
- `model_tests.blood`: the model. Change it together with the loop in `reign`.
- `review_tests.blood`: one test for each fault found in the review of M1.

## Rules

- **No son without a father.** Every path out of `reign` kills and reaps the son first, errors included.
- **Read before judging.** A silence counts only once everything that was in the pipe has been read. Otherwise a slow father would kill a healthy son.
- **The father's absence is not the son's silence.** One look adds at most `LAPSE_NS`, however long the father was away.
- **Ask whether it is dead, then read once more.** The other way round loses its last words.
- Pure code is told the time. Only `lib.blood` looks at the clock.
- `beat` belongs in the loop that does the work, never in a timer.
- Never claim "exactly once", and never hide that a cut-off step has an unknown outcome.
- leikari supervises actors inside a process. Do not rebuild that here.
- Tests use real processes (`/bin/sh`). A new guarantee needs a test that fails when the guarantee is removed.
- `Policy` copies the fields and meaning of leikari's. A dependency on leikari would add `.Random` to what every user must allow, for forty lines.
- Commit per milestone. Do not push or tag without asking.

## Compiler findings (0.0.25)

- An `@inline` function may use a closure parameter in one place only (`block_expand`). `reign` uses `tell` and `stop` in several, so it is not inline. Closures that need services still work.
- A forked `Task` is linear, so `heir` joins it after `Process.exit`, a line that never runs.
- `$` in a string starts an interpolation. A shell script in a test needs `$$`.
- `IoChild` reads 8 KiB at a time, fails with `EINTR` in a cancelled scope, and with `TimedOut` for good once `Command.timeout_ns` has passed.
- `dash` does not take `kill -KILL -- -PID`, only `kill -s KILL -- -PID`. `/bin/kill` takes both.
- `Process.kill` refuses 0 and negative numbers, so a son needs `/bin/kill` to end its own group.
- Two closures passed to one call cannot share a captured `let` if one of them writes it. Use an `Atomic`.
- A locked dependency of a dependency must fit the `caps` of the root package, not only of the member that uses it. That is why `examples` names `kv` directly.
