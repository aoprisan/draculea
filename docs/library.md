# The draculea library

draculea starts a program, watches it, kills it when it hangs and starts it again when it dies. This guide is for using it from Blood. To supervise a program from a shell, see `dracul` in the [README](../README.md#from-a-shell).

The program that watches is the **father**, the program it runs is the **son**. A **life** is one run of the son.

- [A complete program](#a-complete-program)
- [`reign`: the father](#reign-the-father)
- [`Watch`: when is a son dead?](#watch-when-is-a-son-dead)
- [`Policy`: how often to try again](#policy-how-often-to-try-again)
- [`News`, `Death` and `Fate`](#news-death-and-fate)
- [`beat` and `heir`: the son](#beat-and-heir-the-son)
- [Stopping](#stopping)
- [Recipes](#recipes)
- [When something looks wrong](#when-something-looks-wrong)

## A complete program

Add the library, with Blood 0.0.25:

```sh
blood pkg add https://github.com/aoprisan/draculea.git --name=draculea --tag=v0.3.0 --caps Clock,Process,Scheduler,Stdio
```

This program plays both roles: it starts itself again as its own son. The first life fails at job 3, the second one finishes.

```blood
namespace worker

/// The son's work. Life 1 fails half way, to show a restart.
priv fn work(life: str) -> u8 needs { std.sys.Stdio, std.sys.Clock } {
    for job in 1u64..=5 {
        draculea.beat()
        let _ = try std.sys.Stdio.write_out(std.bytes.of_str("job $job\n"))
        if life == "1" && job == 3 { return 7 }
        std.sys.Clock.sleep(std.time.millis(100))
    }
    0
}

priv fn father() -> draculea.Fate needs { std.sys.Process, std.sys.Clock, std.sys.Stdio } fails { std.sys.IoError } {
    let me = std.sys.Process.self_path()?
    let watch = draculea.Watch { silence: std.time.seconds(2) }
    draculea.reign(draculea.Policy {}, watch, { life =>
        let c = std.sys.command(me)
        c.args = ["son", "$life"]
        c
    }, { => false }, { news =>
        match news {
            .Said { bytes, .. } => { let _ = try std.sys.Stdio.write_out(bytes) }
            .Crowned { life, pid } => std.sys.Stdio.eprintln("life $life begins, pid $pid")
            .Died { life, death, .. } => std.sys.Stdio.eprintln("life $life is over: $death")
            .Waiting { wait, .. } => std.sys.Stdio.eprintln("next life in ${wait.ns / 1000000} ms")
        }
    })?
}

pub fn main() -> u8 {
    provide { std.sys.Host, std.tasks.PoolTasks } {
        let args = std.os.args()
        if args.len() == 2 && args[0] == "son" {
            let life = args[1].clone()
            draculea.heir { => work(life) }
        }
        let fate = father() catch {
            std.sys.IoError { kind, path } => { std.sys.Stdio.eprintln("$path: ${kind.message()}"); return 2 }
        }
        std.sys.Stdio.eprintln("$fate")
        if fate is .Done(_) { 0 } else { 1 }
    }
}
```

It prints:

```
life 1 begins, pid 21908
job 1
job 2
job 3
life 1 is over: Death.Code { code: 7 }
next life in 100 ms
life 2 begins, pid 21912
job 1
job 2
job 3
job 4
job 5
Fate.Done { lives: 2 }
```

Life 2 starts again at job 1, because a son's memory is gone when it dies. See [Keep finished work](#keep-finished-work).

## `reign`: the father

```blood
pub fn reign(
    policy: Policy,
    watch: Watch,
    son: u64 -> std.sys.Command,
    stop: () -> bool,
    tell: News -> (),
) -> Fate needs { std.sys.Process, std.sys.Clock } fails { std.sys.IoError }
```

`reign` blocks until the son's work is done, the policy gives up, or `stop` says so. By then the son is dead, together with everything it started in its process group.

| Argument | What it does |
|---|---|
| `policy` | How many restarts are allowed, and how long to wait between them |
| `watch` | What counts as a sign of life, and how long a silence may last |
| `son` | Makes the command for each life. It gets the number of the life, starting at 1 |
| `stop` | Asked about every 50 ms. Return `true` to end the son and `reign` |
| `tell` | Hears everything that happens |

- **`tell` must be quick.** It runs in the father's loop, so nobody watches the son until it returns.
- **Only part of the command counts:** program, arguments, folder and environment. `reign` sets up the streams itself and ignores `timeout_ns`.
- **The son's streams:** standard output goes to `tell` as `.Said`. Standard error goes straight to the father's own. Standard input belongs to draculea.

`reign` fails with an `IoError` in two cases: the very first start fails, for example because the program does not exist, or the system does not let the father watch. In the second case the son is killed first. If a later start fails, that counts as a death, `.Unborn`.

## `Watch`: when is a son dead?

A son whose process ends is always noticed. `Watch` is about the harder case, a son that is still there but does nothing.

| Field | Default | Meaning |
|---|---|---|
| `sign` | `.Beat` | What counts as a sign of life |
| `boot` | 10 s | How long a new son may take until its first sign |
| `silence` | 5 s | How long it may be silent after that |
| `farewell` | `.Term` | The signal that asks a son to leave |
| `mercy` | 5 s | How long it may take to leave when asked, before it is killed |
| `forever` | `false` | Restart also after exit code 0. Otherwise that means the work is done |
| `final_codes` | none | Exit codes after which another life would not help, for example `Codes.of([3, 78])`. See [below](#ask-for-a-person) |

Choose `sign` by what the son can do:

| `sign` | Use it for | A hung son is found |
|---|---|---|
| `.Beat` | a son in Blood that calls `beat` | yes, also if it still logs |
| `.Output` | any program that writes regularly | when it stops writing |
| `.None` | a program that may be quiet for long | never: only its end counts |

- **The default, `.Beat`, kills a program that never beats** once `boot` has passed. For a program that knows nothing of draculea, set `.Output` or `.None`.
- **Give `silence` at least three beats' time.** If one job can take 4 seconds, 5 seconds of silence are too few.
- **Many programs hold back their output** when it does not go to a terminal. With `.Output` they then look silent although they work. Python needs `-u`, for example.
- **Silence is counted only while the father looks.** If he was away, because `tell` was slow or the machine was asleep, a hung son is found late. A healthy one is not blamed for it.

## `Policy`: how often to try again

| Field | Default | Meaning |
|---|---|---|
| `max_restarts` | 2 | Restarts allowed inside `window`, so three lives in all |
| `window` | 60 s | The time in which deaths are counted |
| `backoff` | 100 ms | The wait before the first restart |
| `max_backoff` | 5 s | The longest wait |

- **The wait doubles** with every death in a row: 100 ms, 200 ms, 400 ms and so on, up to `max_backoff`. It starts over once a son has lived for a whole `window`.
- **A constant wait:** set `max_backoff` to 0.
- **With `forever`, a son that leaves with 0 has died too**, and counts towards the limit.
- **Never restart:** set `max_restarts` to 0. The first death ends the reign.
- **Never give up:** set `window` to 0. Then no death is remembered and the wait stays at `backoff`, so do not set that to 0 as well.

## `News`, `Death` and `Fate`

`tell` gets a `News`:

| News | When |
|---|---|
| `.Crowned { life, pid }` | A son was started |
| `.Said { life, bytes }` | It wrote this to standard output. The beats have been taken out |
| `.Died { life, death, lived }` | It died, or could not be started. Not sent when it was done or was stopped |
| `.Waiting { life, wait }` | Life number `life` starts after `wait` |

`.Said` holds whatever had arrived, not whole lines.

`death` says how a life ended:

| Death | Meaning |
|---|---|
| `.Code { code }` | It left with this exit code. A trap in Blood gives 101 |
| `.Signal { number }` | A signal ended it, for example 11 for a segfault |
| `.Silent { quiet }` | It gave no sign for this long, so the father killed it |
| `.Unborn { why }` | It could not be started again |
| `.Unknown` | It is gone, and the system did not say how |

`reign` returns a `Fate`. In each, `lives` counts every start:

| Fate | Meaning | What to do |
|---|---|---|
| `.Done { lives }` | The son left with exit code 0 | Nothing |
| `.Exiled { lives, last }` | It died too often. `last` is the last death | Report it. Restarting did not help |
| `.Abdicated { lives, code }` | The son left with one of `final_codes` | Let a person look. Restarting would not help |
| `.Deposed { lives }` | `stop` said so, or the scope around `reign` was cancelled | Nothing: you asked for it |

## `beat` and `heir`: the son

```blood
draculea.heir { =>
    for job in jobs { draculea.beat(); work(job) }
    0
}
```

**`beat()`** says "I am still working". Call it in the loop that does the work. From a timer or a thread of its own it would only prove that the timer works. It never fails.

**`heir { => ... }`** runs the work and leaves the process with the number it returns. If the father dies first, even by `kill -9`, the son is killed at once with everything in its process group. Without that, a new father would start a second son beside the old one.

- **`heir` never returns.** Nothing after it runs.
- **It works only with `sign: .Beat`.** With another sign it runs the work, but does not notice that the father is gone.
- **It takes over standard input.** The work must not read from there.
- **It needs a scheduler**, such as `std.tasks.PoolTasks` in the program above.
- **To run such a son by hand**, give it no input: `./son </dev/null`. If it has read anything and then the input ends, it believes that its father died, and kills itself.

A beat is one zero byte on standard output. Text never contains one, but binary data does: write that to a file instead.

## Stopping

When `stop` returns `true`, the father sends `SIGTERM`, or what `farewell` says. After `mercy` he kills what is left of the son and its process group. What the son writes meanwhile still reaches `tell`.

- **A son that does not handle `SIGTERM` ends at once.** One that does can [tidy up first](#tidy-up-before-leaving).
- **With `.Output` and `.None` the son's standard input is closed as well,** for programs that wait for its end. With `.Beat` it stays open, because an `heir` takes a closed input for a dead father.
- **In 0.1.0 an `heir` got no `mercy`** and was killed at once. Fixed in 0.1.1.

Still, assume that a son can be cut off at any point. That can happen without `stop` too.

## Recipes

### Supervise a program that is not written in Blood

```blood
let watch = draculea.Watch { sign: .Output, silence: std.time.seconds(30), boot: std.time.seconds(30) }
let fate = draculea.reign(draculea.Policy {}, watch, { _ =>
    let c = std.sys.command("python3")
    c.args = ["-u", "import.py"]
    c
}, { => false }, { news => std.sys.Stdio.eprintln("$news") })?
```

### Stop on Ctrl-C or `SIGTERM`

The father has to catch the signal. Otherwise it ends him alone, and a son that is no `heir` lives on.

```blood
let asked = std.sys.Signals.open([.Term, .Int])?
let fate = try draculea.reign(draculea.Policy {}, draculea.Watch {}, { _ => std.sys.command("./worker") },
    { => (try std.sys.Signals.try_recv(asked)) is .Ok(.Some(_)) }, { _ => })
let _ = try std.sys.Signals.close(move asked)
```

Open the signals before `reign`, so that none is missed.

### Ask for a person

Some troubles stay the same in the next life: a missing setting, or a step that may or may not have happened. Agree on an exit code for them. The father then returns at once, with no wait and no other life:

```blood
let watch = draculea.Watch { final_codes: draculea.Codes.of([3]) }
let fate = draculea.reign(draculea.Policy {}, watch, { _ => std.sys.command("./worker") }, { => false }, { _ => })?
if fate is .Abdicated { code, .. } { std.sys.Stdio.eprintln("exit code $code: please look at it") }
```

Do not choose 101, which is what a trap in Blood gives. Exit code 0 means "done" and only counts here together with `forever`.

### Restart on request

`reign` has no request of its own for that. End it with `stop` and call it again. The new reign has forgotten the deaths of the old one and counts its lives from 1 again. `rule` in [`dracul/main.blood`](../dracul/main.blood) does this for `SIGUSR1`.

### Tidy up before leaving

This is the son's side:

```blood
let asked = std.sys.Signals.open([.Term])?
draculea.heir { =>
    while !((try std.sys.Signals.try_recv(asked)) is .Ok(.Some(_))) {
        draculea.beat()
        work_a_little()
    }
    tidy_up()
    0
}
// Never gets here, but the compiler wants the watcher closed.
let _ = try std.sys.Signals.close(move asked)
```

Open the signals before `heir`. It starts a thread, and if that is older than the watcher, `SIGTERM` still ends the whole process. Be done within `mercy`.

### Keep finished work

A new life starts with nothing. Write to disk what must survive, and let the son read it when it starts. [strigoi](https://github.com/aoprisan/strigoi) does that step by step; [`examples/journal.blood`](../examples/journal.blood) shows both together.

A step that was cut off may or may not have happened, and nobody can tell from the outside. If it must not happen twice, look before you repeat it.

### Beat only while no actor is stuck

A son full of [leikari](https://github.com/aoprisan/leikari) actors has a gap. leikari starts over an actor that crashes, but one whose handler never returns it can only see, not end. draculea can end anything, but it sees only the beats. If the loop that beats is not the thread that hangs, the son looks healthy for ever.

So ask leikari before every beat:

```blood
/// Longer than any message may take.
const STUCK_NS: u64 = 500_000_000

priv fn is_well(group: leikari.Group) -> bool needs { std.sys.Process } {
    while group.next_crash() is .Some(crash) {
        if crash.verdict is .GaveUp { std.sys.Process.exit(1) }
    }
    group.busy(std.time.nanos(STUCK_NS)).is_empty()
}
```

```blood
if is_well(group) { draculea.beat() }
```

- **A crash** stays leikari's business. The father hears nothing of it.
- **A hang** stops the beats, and the father kills the son after `STUCK_NS` and `silence` together.
- **If leikari gives up,** the son leaves with an error, and the father gives it a new life. It leaves with `exit`, because a `scope` would wait for the other actors, and one of them may hang.
- **Waiting inside a handler counts as work,** also for an `ask`. Choose `STUCK_NS` longer than that.
- **Only actors are watched.** Other threads, such as a stream of kvisl, can still hang unseen.
- **Ask the outermost group** if you have groups in groups.

[`examples/crew.blood`](../examples/crew.blood) shows a crash and a hang.

### Wait longer than `silence`

A son that sleeps does not beat. In your own loop, sleep in short pieces. But some libraries sleep for you: strigoi's `sleep_until`, `haunt` and `vigil` do, and with the default `silence` of 5 seconds the father kills a healthy son in the middle of the wait.

If they sleep through `std.sys.Clock`, as these three do, give them a clock that beats:

```blood
pub layer BeatingClock: std.sys.Clock needs { std.sys.Clock, std.sys.Stdio } {
    fn sleep(d: std.time.Duration) {
        let end = std.sys.Clock.now() + (if d.ns < 0 { 0 } else { d.ns.to_u64() })
        while true {
            draculea.beat()
            let now = std.sys.Clock.now()
            if now >= end { return }
            std.sys.Clock.sleep(std.time.nanos(std.num.min(end - now, 500_000_000)))
        }
    }
    ..
}
```

```blood
provide { BeatingClock } { strigoi.sleep_until(mut l, "wait", deadline)? }
```

- **Put it around the wait, not around the whole son.** With it, a loop that sleeps and never gets anywhere looks alive.
- **It covers sleeping only.** A try inside `haunt` that takes long still has to beat by itself.
- **For a wait of hours**, an omen with a deadline is better: the journal is free meanwhile, and your own loop beats.

[`examples/patience.blood`](../examples/patience.blood) runs the same job with a plain clock and with this one.

### Several sons

`reign` keeps one son. For several, call it once in a `fork` each. If they depend on each other, copy `House` from [`examples/house.blood`](../examples/house.blood).

## When something looks wrong

| What you see | Likely reason |
|---|---|
| Every life ends as `.Silent` after 10 s | The son never beats. Call `beat`, or set `sign` to `.Output` or `.None` |
| `.Silent` although the program writes | It holds its output back, or `sign` is `.Beat` |
| `.Silent` now and then | One job takes longer than `silence`. Raise it, or beat more often |
| `.Silent` during a wait of strigoi | It sleeps without beating. See [Wait longer than `silence`](#wait-longer-than-silence) |
| A son that does nothing is never killed | The loop that beats is not the thread that hangs. See [Beat only while no actor is stuck](#beat-only-while-no-actor-is-stuck) |
| Nothing arrives as `.Said` | The son writes to standard error, or holds its output back |
| `reign` fails at once | The program does not exist or may not be run. `path` in the error names it |
| `.Exiled` very soon | The son dies at every start. Look at `last` and at its standard error |
| The son is still there after `kill -9` on the father | It is not in `heir`, or `sign` is not `.Beat` |
| A process outlives the son | It left the process group, for example with `setsid` |

What draculea cannot do is listed under [Limits](../README.md#limits) in the README.
