#!/bin/bash
# Runs a command in a Podman sandbox without an image: an empty root, the host's /usr read-only, no network.
# usage: sandbox.sh <name> <work directory, writable> <read-only path>... -- <command>...
set -euo pipefail
name=$1; work=$2; shift 2
root=$(mktemp -d); mkdir "$root"/{usr,proc,dev,tmp,etc}
for link in bin sbin lib lib64; do if [ -L "/$link" ]; then ln -s "$(readlink "/$link")" "$root/$link"; fi; done
mounts=(-v /usr:/usr:ro -v "$work:$work")
while [ "$1" != -- ]; do mounts+=(-v "$1:$1:ro"); shift; done; shift
exec podman run --rm --name "$name" --network none --read-only --cap-drop all \
  --security-opt no-new-privileges --userns keep-id --log-driver none --unsetenv-all \
  -e PATH=/usr/local/bin:/usr/bin -e HOME="$work" -e SONAR_USER_HOME="$work/.sonar" \
  -e SONAR_TOKEN=placeholder -e LC_ALL=C.UTF-8 "${mounts[@]}" -w "$work" --rootfs "$root" "$@"
