#!/usr/bin/env bash
# Create a long-lived runtime container for the s390x opencode binary, with its binary, config, data and work
# directories on the host so they survive the container being recreated.
# Usage: run-container.sh <image> [name] [host-dir]
#   host-dir (default $HOME/opencode-s390x) must hold bin/opencode; config/, share/ and work/ are created.
# The image only needs glibc 2.34+ (RHEL 9 or 10, UBI 9 or 10); Node and Bun are not required.
set -euo pipefail
img=${1:?usage: run-container.sh <image> [name] [host-dir]}
name=${2:-opencode-z}
dir=${3:-$HOME/opencode-s390x}
[ -x "$dir/bin/opencode" ] || { echo "missing $dir/bin/opencode" >&2; exit 1; }
mkdir -p "$dir/config" "$dir/share" "$dir/work"
if ! podman container exists "$name"; then
  # --init: a reaping PID 1, so background servers and PTY children are cleaned up.
  podman run -d --init --name "$name" -u root -e HOME=/root --security-opt label=disable \
    -v "$dir/bin:/opt/opencode/bin" -v "$dir/config:/root/.config/opencode" \
    -v "$dir/share:/root/.local/share/opencode" -v "$dir/work:/work" \
    --entrypoint /bin/sleep "$img" infinity > /dev/null
fi
podman exec "$name" bash -c 'ln -sfn /opt/opencode/bin/opencode /usr/local/bin/opencode; uname -m; ldd --version | head -1; opencode --version'
