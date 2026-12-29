#!/bin/bash
# usage: scan.sh <none|bwrap> <port>. A whole analysis through the proxy, with and without the sandbox.
set -euo pipefail
kind=$1; port=$2; here=$(cd "$(dirname "$0")" && pwd); shared=$(cd "$here/../podman" && pwd)
work=$RUNNER_TEMP/scan-$kind; sock=$RUNNER_TEMP/sock-$kind; mkdir -p "$work" "$sock"
TOKEN_FILE=$RUNNER_TEMP/token node "$shared/proxy.mjs" "$sock/p.sock" "$RUNNER_TEMP/requests-$kind.log" http://127.0.0.1:9000 "$port" & proxy=$!
trap 'kill $proxy' EXIT
for _ in $(seq 50); do [ -S "$sock/p.sock" ] && break; sleep .1; done
node=$(readlink -f "$(command -v node)")
command=("$node" "$shared/relay.mjs" "$sock/p.sock" "$port" "$RUNNER_TEMP/cli/bin/sonar-scanner"
  "-Dsonar.host.url=http://127.0.0.1:$port" "-Dsonar.projectKey=$kind" "-Dsonar.projectBaseDir=$shared/project" -Dsonar.sources=.
  "-Dsonar.working.directory=$work/scannerwork" -Dsonar.scm.disabled=true)
if [ "$kind" = bwrap ]; then "$here/sandbox.sh" "$work" "$shared" "$RUNNER_TEMP/cli" "$sock" "$node" -- "${command[@]}"
else cd "$work"; env -i PATH=/usr/local/bin:/usr/bin HOME="$work" SONAR_USER_HOME="$work/.sonar" SONAR_TOKEN=placeholder LC_ALL=C.UTF-8 "${command[@]}"; fi
