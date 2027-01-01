# Changelog

Versions follow [Semantic Versioning](https://semver.org). Before 1.0 a minor version may break something; it says so here.

## 0.3.4 (2027-01-01)

For Blood 0.0.30. The library and `dracul` are the same as in 0.3.3.

## 0.3.3 (2026-12-30)

For Blood 0.0.28. The library and `dracul` are the same as in 0.3.2.

## 0.3.2 (2026-12-30)

For Blood 0.0.27. The library and `dracul` are the same as in 0.3.1.

## 0.3.1 (2026-12-29)

For Blood 0.0.26. The library and `dracul` are the same as in 0.3.0.

- The recipe for [waiting longer than `silence`](docs/library.md#wait-longer-than-silence) uses the heartbeat of strigoi 0.6 in place of a clock written by hand. The examples use strigoi 0.6 too.

## 0.3.0 (2026-12-29)

The library is the same as in 0.2.0. Only `dracul` changed.

- **Behaves differently:** when `dracul` is killed, even with `kill -9`, its program now dies as well, whatever it is written in. Before, only an `heir` did, and the next `dracul` started a second program beside the old one. For this `dracul` runs a small `/bin/sh` as a guard.

## 0.2.0 (2026-12-29)

- **May break:** `Fate` has a new case, `.Abdicated`, so a `match` on it needs one more arm.
- Two recipes in the [guide](docs/library.md#recipes), each with an example: beat only while no leikari actor is stuck, and wait longer than `silence`.
- `Watch.final_codes`, and `--final` for `dracul`: exit codes by which a son says that it needs a person, not another life.
- `SIGUSR1` makes `dracul` restart its program politely. That does not count as a death.
- `Watch.farewell`, and `--signal` for `dracul`: the signal that asks a son to leave, if it is not `SIGTERM`.
- `dracul` tells the program the number of its life, in `DRACUL_LIFE`.
- `dracul --nohup` goes on when the terminal closes.
- Fixed: when nobody read the output of `dracul`, it did not hear signals and did not notice that the program hung. Now up to 1 MiB of output waits while it goes on watching, and signals are always heard. After a stop, output that nobody takes is dropped, and `dracul` says how much.

## 0.1.1 (2026-12-28)

- Fixed: an `heir` that is asked to leave now gets its `mercy`. In 0.1.0 it was killed at once, because the father closed its standard input first. With `Sign.Beat` that stays open now until the son has left. With the other signs nothing changes.
- [A guide to the library](docs/library.md).
- A soak test, `just soak`.

## 0.1.0 (2026-12-28)

The first release, for Blood 0.0.25.

- `reign`: starts a son, listens for signs of life, kills it when it hangs and restarts it when it dies, within a limit and with backoff.
- `beat` and `heir`: for sons written in Blood. An `heir` does not outlive its father, and neither does what it started.
- `dracul`: the command, for any program.
- Examples: one son, several sons with leikari, and a son that goes on where it was cut off with strigoi.
