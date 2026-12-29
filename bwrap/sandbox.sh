#!/bin/bash
# Runs a command in a Bubblewrap sandbox: the host's /usr read-only, no network, no nested namespaces.
# usage: sandbox.sh <work directory, writable> <read-only path>... -- <command>...
set -euo pipefail
work=$1; shift
options=(--unshare-all --unshare-user --disable-userns --die-with-parent --new-session --clearenv
  --setenv PATH /usr/local/bin:/usr/bin --setenv HOME "$work" --setenv SONAR_USER_HOME "$work/.sonar"
  --setenv SONAR_TOKEN placeholder --setenv LC_ALL C.UTF-8
  --ro-bind /usr /usr --proc /proc --dev /dev --tmpfs /tmp)
for link in bin sbin lib lib64; do if [ -L "/$link" ]; then options+=(--symlink "$(readlink "/$link")" "/$link"); fi; done
while [ "$1" != -- ]; do options+=(--ro-bind "$1" "$1"); shift; done; shift
# bwrap stays in the sandbox as process 1, and --clearenv leaves its own environment readable in /proc/1/environ.
clean=(/usr/bin/env -i); if [ -n "${CLEARENV_ONLY:-}" ]; then clean=(); fi
exec "${clean[@]}" /usr/bin/bwrap "${options[@]}" --bind "$work" "$work" --chdir "$work" "$@" < /dev/null
