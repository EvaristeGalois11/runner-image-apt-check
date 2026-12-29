#!/bin/bash
# Prints one RESULT line per property of the sandbox.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd); base=$(mktemp -d -p "${RUNNER_TEMP:-/tmp}"); mkdir "$base"/{work,secret}
export MARKER=host-only-value; echo "$MARKER" > "$base/secret/file"
result() { echo "RESULT $1: $2"; }
s=$(date +%s%N); "$here/sandbox.sh" c1 "$base/work" -- /usr/bin/true && result start "ok, $((($(date +%s%N)-s)/1000000)) ms" || result start FAILED
s=$(date +%s%N); "$here/sandbox.sh" c2 "$base/work" -- /usr/bin/true && result "second start" "ok, $((($(date +%s%N)-s)/1000000)) ms" || result "second start" FAILED
inside() { "$here/sandbox.sh" "c$RANDOM" "$base/work" "$here" -- "$@" 2>&1; }
result status "$(inside /usr/bin/grep -E '^(Uid|CapEff|NoNewPrivs|Seccomp):' /proc/self/status | tr -s '\t\n' ' ')"
result "environment names" "$(inside /usr/bin/env | cut -d= -f1 | sort | tr '\n' ' ')"
inside /usr/bin/bash -c "cat /proc/[0-9]*/environ | tr '\0' '\n' | grep -q MARKER" && result "host variable" VISIBLE || result "host variable" hidden
inside /usr/bin/cat "$base/secret/file" | grep -q "$MARKER" && result "host file" VISIBLE || result "host file" hidden
inside /usr/bin/bash -c 'echo > /dev/tcp/1.1.1.1/443' > /dev/null && result internet REACHABLE || result internet blocked
inside /usr/bin/bash -c 'echo > /dev/tcp/169.254.169.254/80' > /dev/null && result "cloud metadata" REACHABLE || result "cloud metadata" blocked
inside /usr/bin/touch "$here/x" > /dev/null && result "read-only mount" WRITABLE || result "read-only mount" protected
inside /usr/bin/bash -c 'echo ok > written' && [ -O "$base/work/written" ] && result "work directory" "writable, owned by the runner's user" || result "work directory" WRONG
inside /usr/bin/unshare -Ur /usr/bin/true > /dev/null && result "nested user namespace" ALLOWED || result "nested user namespace" blocked
# Cancelling: the runner kills the action's process tree, so does the container survive its client?
"$here/sandbox.sh" survivor "$base/work" -- /usr/bin/sleep 60 & client=$!
sleep 3; kill -9 "$client"; wait "$client" 2> /dev/null; sleep 1
[ -n "$(podman ps -q --filter name=survivor)" ] && result "after killing the client" "container STILL RUNS" || result "after killing the client" "container stopped"
podman rm -f -t 0 survivor > /dev/null 2>&1; [ -z "$(podman ps -q --filter name=survivor)" ] && result "podman rm" "removes it" || result "podman rm" FAILED
