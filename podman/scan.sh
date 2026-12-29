#!/bin/bash
# usage: scan.sh <none|podman> <port>. A whole analysis through the proxy, with and without the sandbox.
set -euo pipefail
kind=$1; port=$2; here=$(cd "$(dirname "$0")" && pwd); work=$RUNNER_TEMP/scan-$kind; sock=$RUNNER_TEMP/sock-$kind
mkdir -p "$work" "$sock"; project=$here/project
TOKEN_FILE=$RUNNER_TEMP/token node "$here/proxy.mjs" "$sock/p.sock" "$RUNNER_TEMP/requests-$kind.log" http://127.0.0.1:9000 "$port" & proxy=$!
trap 'kill $proxy' EXIT
for _ in $(seq 50); do [ -S "$sock/p.sock" ] && break; sleep .1; done
command=("$(readlink -f "$(command -v node)")" "$here/relay.mjs" "$sock/p.sock" "$port" "$RUNNER_TEMP/cli/bin/sonar-scanner"
  "-Dsonar.host.url=http://127.0.0.1:$port" "-Dsonar.projectKey=$kind" "-Dsonar.projectBaseDir=$project" -Dsonar.sources=.
  "-Dsonar.working.directory=$work/scannerwork" -Dsonar.scm.disabled=true)
if [ "$kind" = podman ]; then "$here/sandbox.sh" scan "$work" "$here" "$RUNNER_TEMP/cli" "$sock" -- "${command[@]}"
else cd "$work"; env -i PATH=/usr/local/bin:/usr/bin HOME="$work" SONAR_USER_HOME="$work/.sonar" SONAR_TOKEN=placeholder LC_ALL=C.UTF-8 "${command[@]}"; fi
