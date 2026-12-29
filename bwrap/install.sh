#!/bin/bash
# Makes the sandbox work, using sudo only when it has to. Says which steps were needed.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); work=$(mktemp -d -p "${RUNNER_TEMP:-/tmp}")
works() {
  # shellcheck disable=SC2016
  "$here/sandbox.sh" "$work" -- /usr/bin/bash -c '! unshare -Ur true && ! (echo > /dev/tcp/1.1.1.1/443)' > "$work/out" 2>&1 && return
  echo "sandbox test failed: $(tail -n 3 "$work/out" | tr '\n' ' ')"; return 1
}
finish() { echo "RESULT setup: $1, $((($(date +%s%N) - start) / 1000000)) ms"; exit; }
start=$(date +%s%N)
works && finish "used as it is, no sudo"
steps=()
if [ ! -x /usr/bin/bwrap ]; then
  # Only Ubuntu's own source: a failure of another repository can't matter. The other lists are kept.
  ubuntu=(-o Dir::Etc::sourcelist=/etc/apt/sources.list.d/ubuntu.sources -o Dir::Etc::sourceparts=/dev/null
    -o APT::Get::List-Cleanup=0 -o DPkg::Lock::Timeout=60)
  sudo -n apt-get "${ubuntu[@]}" update
  sudo -n DEBIAN_FRONTEND=noninteractive NEEDRESTART_SUSPEND=1 apt-get "${ubuntu[@]}" install -y --no-install-recommends bubblewrap
  steps+=("package installed")
  works && finish "${steps[*]}"
fi
sudo -n apparmor_parser --replace <<'P'
abi <abi/4.0>,
include <tunables/global>
profile sonar_fork_analysis_bwrap /usr/bin/bwrap flags=(unconfined) {
  userns,
}
P
steps+=("AppArmor rule loaded")
works && finish "${steps[*]}"
echo "RESULT setup: FAILED after ${steps[*]}"; exit 1
