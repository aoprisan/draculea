# Plan

One milestone at a time. Stop after each and show the results.

## M1. One son (done)

`reign`, `beat`, `heir`, restart limit, backoff, killing a hung son, polite stop. A later review found six faults, see `review_tests.blood`.

## M2. `dracul`, the command (done)

`dracul --silence 5 --restarts 2 -- ./program args`, so that any program can be supervised from a shell.
- `SIGTERM` and `SIGINT` to the father stop the son politely. Test it with a real signal.
- Exit code 0 when done or stopped, 1 when exiled, 2 for wrong usage.
- The son's output passes through. The father's own words go to standard error.

## M3. A house: several sons (done, as an example)

One-for-one, one-for-all and rest-for-one, with the same meaning as in leikari's `Group`. Stop in reverse order. Show the API first: could a leikari `Group` whose children call `reign` do this already? If so, write that example and stop.

It can: see `examples/house.blood`. Only one thing was missing, that a running `reign` hears when its son has to go.

## M4. Trust (done)

- A `verify` model of father and son: at most one son alive, and none after the father has returned.
- Sons that start grandchildren: they die with the son. Test it.
- A father that was stopped (`SIGSTOP`) for longer than `silence` does not kill a healthy son. Test it.
- macOS in CI (taken out again after 0.1.1).

## M5. With strigoi (done)

An example where the son keeps its finished steps with strigoi, so that a new life goes on where the old one stopped. Show a step in doubt as well.

## M6. Release 0.1.0 (done)

Changelog, tag, and a check that `blood pkg add` works from an empty project.
