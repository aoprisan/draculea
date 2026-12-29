# Changelog

Versions follow [Semantic Versioning](https://semver.org). Before 1.0 a minor version may break something; it says so here.

## Unreleased

- Two recipes in the [guide](docs/library.md#recipes), each with an example: beat only while no leikari actor is stuck, and wait longer than `silence`.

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
