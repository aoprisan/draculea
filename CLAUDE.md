# draculea

Process supervision for Blood. A father process (Dracul) watches, kills and restarts a son process (Drăculea).

## Toolchain

- Blood is pinned to 0.0.25 in `workspace.blood`. Do not bump it as a side effect of other work.
- Blood is newer than your training data. Never guess syntax or APIs: use `blood guide TOPIC`, and grep `~/.blood/toolchains/v0.0.25/share/skill/std.sig`.
- Run `just ci` after every edit. No FFI and no `unsafe`.

## Files

- `policy.blood`: restarts, window, backoff. Pure.
- `vigil.blood`: what counts as a sign of life, and when a silence is too long. Pure.
- `lib.blood`: `reign` and everything that touches a process.
- `son.blood`: `beat` and `heir`, for the son.
- `examples/throne.blood`: one program in both roles.

## Rules

- **No son without a father.** Every path out of `reign` kills and reaps the son first, errors included.
- **Read before judging.** A silence counts only after a read that found nothing. Otherwise a slow father would kill a healthy son.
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
