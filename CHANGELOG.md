# Changelog

Versions follow [Semantic Versioning](https://semver.org). Before 1.0 a minor version may break something; it says so here.

## Unreleased

- [A guide to the library](docs/library.md).
- Known limit, in 0.1.0 as well: an `heir` that is asked to leave is killed at once, without `mercy`.
- A soak test, `just soak`. No change to the library or to `dracul`.

## 0.1.0 (2026-12-28)

The first release, for Blood 0.0.25.

- `reign`: starts a son, listens for signs of life, kills it when it hangs and restarts it when it dies, within a limit and with backoff.
- `beat` and `heir`: for sons written in Blood. An `heir` does not outlive its father, and neither does what it started.
- `dracul`: the command, for any program.
- Examples: one son, several sons with leikari, and a son that goes on where it was cut off with strigoi.
