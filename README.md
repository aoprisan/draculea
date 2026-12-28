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

## Use it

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

`just demo` shows a son that dies of a trap, then hangs, then does its work.

## Limits

- **A son's memory is gone after a restart.** What must survive belongs on disk.
- **A step that was cut off has an unknown outcome.** The father cannot know whether a command went out before the crash.
- **A beat proves only that the loop turns**, not that its results are right.
- **Only a son that runs inside `heir` leaves when its father is killed.** Another program lives on, and a new father would start a second one beside it.
- **The son's standard input and output belong to the father.** Beats are zero bytes on standard output, so a son must not write binary data there.
- **`tell` runs in the father's loop.** While it blocks, nobody watches the son.
- **One son per call.** For several, `fork` one `reign` each.
- **Linux and macOS only.** Tested on Linux x86-64 so far.
- **Not real-time.** The father looks up about every 50 ms, and later on a busy machine.

## Licence

[MIT](LICENSE)
