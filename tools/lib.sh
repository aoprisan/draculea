# Shared by the test scripts here. Works on Linux and macOS.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Is process $1 there, and not only waiting to be buried?
alive() {
    local state
    state=$(ps -o stat= -p "$1" 2>/dev/null) || return 1
    case "$state" in ''|*Z*) return 1 ;; esac
}

# Waits up to $1 seconds for the rest of the command line to succeed.
within() {
    local tries=$(($1 * 20))
    shift
    for _ in $(seq "$tries"); do "$@" && return 0; sleep 0.05; done
    return 1
}

gone() { ! alive "$1"; }
says() { grep -q -- "$2" "$1" 2>/dev/null; }
