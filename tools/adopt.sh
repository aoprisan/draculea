#!/usr/bin/env bash
# Adds draculea to an empty project, as a stranger would, and runs the README's example there.
# Takes the last commit of this checkout. With arguments, what they name instead:
#   tools/adopt.sh https://github.com/aoprisan/draculea.git --tag=v0.1.0
set -euo pipefail
cd "$(dirname "$0")/.."
. tools/lib.sh
if [ $# -eq 0 ]; then
    git clone -q --no-local . "$tmp/origin"
    set -- "file://$tmp/origin" "--rev=$(git rev-parse HEAD)"
fi
toolchain=$(sed -n 's/.*toolchain: "\(.*\)".*/\1/p' workspace.blood)
mkdir "$tmp/stranger"
cd "$tmp/stranger"
cat >package.blood <<END
Package {
    name: "stranger"
    entry: "stranger.main"
    toolchain: "$toolchain"
}
END
blood pkg add "$1" --name=draculea "$2" --caps Clock,Process,Scheduler,Stdio
cat >main.blood <<'END'
namespace stranger

priv fn father(me: str) -> draculea.Fate needs { std.sys.Process, std.sys.Clock, std.sys.Stdio } fails { std.sys.IoError } {
    draculea.reign(draculea.Policy {}, draculea.Watch {}, { life =>
        let c = std.sys.command(me)
        c.args = ["$life"]
        c
    }, { => false }, { news => std.sys.Stdio.eprintln("$news") })?
}

pub fn main() -> u8 {
    provide { std.sys.Host, std.tasks.PoolTasks } {
        let args = std.os.args()
        if args.len() == 1 {
            let life = args[0].clone()
            draculea.heir { =>
                for _ in 0u64..3 { draculea.beat(); std.sys.Clock.sleep(std.time.millis(20)) }
                if life == "1" { 7 } else { 0 }
            }
        }
        let fate = try father(std.sys.Process.self_path() ?? "")
        if fate is .Ok(.Done { lives: 2 }) { 0 } else { 1 }
    }
}
END
blood check
blood run stranger.main
echo "ok: draculea works in an empty project"
