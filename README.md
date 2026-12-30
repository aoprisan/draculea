# draculea

A father process that keeps its son process alive, for Blood.

**Experimental.** Blood is early pre-alpha, and so is this. Do not use it to control real equipment.

The name: Drăculea is old Romanian for "son of Dracul". Vlad III Drăculea took the throne of Wallachia three times, so three lives is the default.

## Why

[leikari](https://github.com/aoprisan/leikari) restarts actors inside one process. Two things are out of its reach, as its README says: a trap ends the whole process, and a handler that never returns cannot be ended. draculea works one level up, with processes. It can do both.

| | leikari | draculea |
|---|---|---|
| Unit | an actor in a task | a program in a process |
| Survives a declared failure | yes | yes |
| Survives a trap or a segfault | no | yes |
| Ends something that hangs | no | yes, with `SIGKILL` |
| Keeps the mailbox | yes | no: memory is gone |
| Cost of a restart | tiny | a new process |

## From a shell

`dracul` supervises any program:

```sh
just install                                     # into ~/.local/bin
dracul --silence 5 --restarts 2 -- ./program args
```

Here the program is killed when it writes nothing for five seconds, and restarted at most twice a minute. Without `--silence` only its end counts. `dracul --help` lists the rest.

- `SIGTERM`, `SIGINT`, `SIGHUP` and `SIGQUIT` stop the program politely: it gets `SIGTERM`, and `SIGKILL` after `--mercy` seconds.
- `--final 3,78` names exit codes after which a restart would not help, because the program needs a person.
- `SIGUSR1` restarts the program politely, for example after a new build. That does not count as a death. If the new one cannot be started, `dracul` leaves with 1.
- `--signal INT` asks the program to leave with another signal than `SIGTERM`. A script that starts `dracul` with `&` makes it and the program ignore `SIGINT` and `SIGQUIT`, so choose another one there.
- The program finds the number of its life in `DRACUL_LIFE`, starting at 1.
- If `dracul` itself is killed, even with `kill -9`, the program dies with everything in its process group. A guard sees to it: a small `/bin/sh` beside the program, which you will find in the list of processes. Without `/bin/sh`, or if somebody kills the guard, `dracul` says so and goes on.
- The exit code is 0 when the program is done or was stopped, 1 when it died too often or nobody reads its output any more, 2 for wrong usage or a program that cannot be started, and 3 when it left with a `--final` code.
- The program's output passes through. `dracul` itself writes to standard error. If nobody reads for a while, up to 1 MiB waits. After a signal the reader has until the end of `--mercy`, and at least a second, to take the rest. What it leaves is dropped, and `dracul` says how much.
- With `--nohup` it goes on when the terminal closes. Send its output to a file then, or it stops because nobody reads it.
- The program's standard input stays open and empty.

## In Blood

With Blood 0.0.28, in your project:

```sh
blood pkg add https://github.com/aoprisan/draculea.git --name=draculea --tag=v0.3.3 --caps Clock,Process,Scheduler,Stdio
```

The father:

```blood
let fate = draculea.reign(draculea.Policy {}, draculea.Watch {}, { life =>
    let c = std.sys.command("./worker")
    c.args = ["$life"]
    c
}, { => false }, { news => std.sys.Stdio.eprintln("$news") })?
```

The son, if it is written in Blood:

```blood
draculea.heir { =>
    for job in jobs { draculea.beat(); work(job) }
    0
}
```

Any other program works too, with `Watch { sign: .Output }` or `.None`.

[The library guide](docs/library.md) explains every setting, with a complete program and recipes.

## Examples

- `just demo`: a son dies of a trap, then hangs, then does its work.
- `just house`: three sons that depend on each other, as children of a leikari `Group`. One-for-one, one-for-all and rest-for-one work as they do there, and the sons leave in reverse order. Copy `House` from [`examples/house.blood`](examples/house.blood) if you need it.
- `just journal`: a son keeps its finished steps with [strigoi](https://github.com/aoprisan/strigoi), so a new life goes on where the old one was cut off. One step ends up in doubt, and a person has to settle it.
- `just crew`: a son full of [leikari](https://github.com/aoprisan/leikari) actors. A crash stays inside, and a hang stops the beats.
- `just patience`: a son that waits longer than `silence` and is not killed for it.

## What is checked

- Tests with real processes and real signals, for the library and for `dracul`.
- A model of father and son, in every order of events: at most one son alive, none after `reign` has returned, and no healthy one killed. The model mirrors the code by hand.
- What a son started in its process group dies with it, also when the father is killed and the son is an `heir`.
- Thousands of sons in a row, every night: no process, file descriptor or memory may be left behind.
- A father that was stopped for longer than `silence` does not kill a healthy son.

## Limits

- **A son's memory is gone after a restart.** What must survive belongs on disk.
- **A step that was cut off has an unknown outcome.** The father cannot know whether a command went out before the crash.
- **A beat proves only that the loop turns**, not that its results are right.
- **When a father in Blood is killed with `kill -9`, only a son inside `heir` leaves with him,** and only if he watches for `.Beat`. Another program lives on, and a new father would start a second one beside it. `dracul` has a guard against that, see above.
- **The guard of `dracul` can fail too:** if it is killed together with `dracul`, or if `dracul` dies in the instant between a start and telling the guard. A program that leaves its process group is killed, but not what it started there.
- **A process that leaves the son's process group escapes**, for example with `setsid`. Daemons do that.
- **The son's standard input and output belong to the father.** Beats are zero bytes on standard output, so a son must not write binary data there.
- **`tell` runs in the father's loop.** While it blocks, nobody watches the son. With `dracul` that happens only when the reader of its output is more than 1 MiB behind, and signals are heard even then.
- **In a cancelled scope the son's last words are lost**, because nothing can be read there any more.
- **`nohup dracul` still stops when the terminal closes.** Use `dracul --nohup`, and send its output to a file.
- **One son per call.** For several, see `just house`.
- **Linux and macOS only.** Tested on Linux, on x86-64 and ARM. macOS was in CI up to 0.1.1 and is no longer tested.
- **Not real-time.** The father looks up about every 50 ms, and later on a busy machine. Silence is counted only while he looks, so a hung son can be found late, but never early.

## Licence

[MIT](LICENSE)
