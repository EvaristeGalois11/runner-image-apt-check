#!/bin/bash
# Prints one RESULT line per property of the sandbox. Fails if one is wrong.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd); base=$(mktemp -d -p "${RUNNER_TEMP:-/tmp}"); mkdir "$base"/{work,secret}
export MARKER=host-only-value; echo "$MARKER" > "$base/secret/file"; wrong=0
result() { echo "RESULT $1: $2"; }
bad() { result "$1" "$2"; wrong=1; }
inside() { "$here/sandbox.sh" "$base/work" "$here" -- "$@" 2>&1; }
for run in first second; do
  s=$(date +%s%N); inside /usr/bin/true && result "$run start" "ok, $((($(date +%s%N) - s) / 1000000)) ms" || bad "$run start" FAILED
done
result version "$(/usr/bin/bwrap --version)"
result status "$(inside /usr/bin/grep -E '^(Uid|Groups|CapEff|NoNewPrivs|Seccomp):' /proc/self/status | tr -s '\t\n' ' ')"
result "AppArmor label" "$(inside /usr/bin/cat /proc/self/attr/current | tr -d '\0')"
result "environment names" "$(inside /usr/bin/env | cut -d= -f1 | sort | tr '\n' ' ')"
result "processes visible" "$(inside /usr/bin/bash -c 'ls -d /proc/[0-9]* | wc -l')"
# Each of these commands must fail inside the sandbox. The host run shows whether it can succeed at all.
refused() {
  local name=$1 host; shift
  "$@" > /dev/null 2>&1 && host="works outside" || host="fails outside too"
  if inside "$@" > /dev/null; then bad "$name" "POSSIBLE INSIDE"; else result "$name" "blocked ($host)"; fi
}
variable=(/usr/bin/bash -c "cat /proc/[0-9]*/environ 2> /dev/null | tr '\0' '\n' | grep -q ^MARKER=")
refused "host variable" "${variable[@]}"
CLEARENV_ONLY=1 inside "${variable[@]}" > /dev/null && result "host variable with --clearenv alone" "READABLE in /proc/1/environ" || result "host variable with --clearenv alone" blocked
refused "host file" /usr/bin/cat "$base/secret/file"
refused internet /usr/bin/bash -c 'echo > /dev/tcp/1.1.1.1/443'
refused "cloud metadata" /usr/bin/timeout 5 /usr/bin/bash -c 'echo > /dev/tcp/169.254.169.254/80'
refused "Docker socket" /usr/bin/test -S /run/docker.sock
refused sudo /usr/bin/sudo -n true
refused "write to a read-only mount" /usr/bin/touch "$here/x"
refused "write to /usr" /usr/bin/touch /usr/x
refused "nested user namespace" /usr/bin/unshare -Ur /usr/bin/true
inside /usr/bin/bash -c 'echo ok > written' && [ -O "$base/work/written" ] && result "work directory" "writable, owned by the runner's user" || bad "work directory" WRONG
rm -f "$here/x"
for signal in KILL TERM INT; do
  RUNNER_TEMP="$base" node "$here/stopped/index.mjs" 4711 & parent=$!
  for _ in $(seq 50); do pgrep -fx '(/usr/bin/)?sleep 4711' > /dev/null && break; sleep .1; done
  pgrep -fx '(/usr/bin/)?sleep 4711' > /dev/null || bad "parent killed by $signal" "the sandbox never started"
  kill -s "$signal" "$parent"; wait "$parent" 2> /dev/null; sleep 1
  pgrep -fx '(/usr/bin/)?sleep 4711' > /dev/null && { bad "parent killed by $signal" "sandbox STILL RUNS"; pkill -fx '(/usr/bin/)?sleep 4711'; } || result "parent killed by $signal" "sandbox stopped"
done
exit "$wrong"
