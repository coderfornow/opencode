#!/bin/sh
# Copies the opencode checkout's process-daemon into this build context (without target/).
set -eu
repo=${1:?usage: prepare-context.sh /path/to/opencode}
here=$(cd "$(dirname "$0")" && pwd)
rm -rf "$here/process-daemon" && mkdir "$here/process-daemon"
tar -C "$repo/packages/process-daemon" --exclude=./target -cf - . | tar -C "$here/process-daemon" -xf -
echo "context ready: $here"
