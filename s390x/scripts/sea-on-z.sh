#!/usr/bin/env bash
# Repackage the output of `build:node` (OPENCODE_TARGET=linux-s390x) so the SEA can be generated on s390x.
# A little-endian host writes the big-endian target's .init_array in the wrong byte order.
#
# Usage, on the x64/arm64 host after build:node:  s390x/scripts/sea-on-z.sh pack <out.tgz>
# Then, on s390x:                                 tar -xzf out.tgz && s390x/scripts/sea-on-z.sh build <node-ffi>
set -euo pipefail

case "${1:-}" in
  pack)
    cli="$(cd "$(dirname "$0")/../../packages/cli" && pwd)"
    out="$(cd "$(dirname "${2:?output .tgz}")" && pwd)/$(basename "$2")"
    stage="$(mktemp -d)"
    mkdir -p "$stage/dist-node"
    cp "$cli/dist-node/opencode.mjs" "$stage/dist-node/"
    cp -R "$cli/dist-node/assets" "$stage/dist-node/"
    CLI="$cli" node -e '
      const fs = require("fs")
      const c = JSON.parse(fs.readFileSync(process.env.CLI + "/dist-node/sea.json", "utf8"))
      c.executable = "NODE_FFI"
      c.output = "opencode"
      c.assets = Object.fromEntries(Object.entries(c.assets).map(([k, v]) => [k, v.replace(process.env.CLI + "/", "")]))
      const left = Object.values(c.assets).filter((v) => v.startsWith("/"))
      if (left.length) throw new Error("assets outside packages/cli: " + left.join(", "))
      fs.writeFileSync(process.argv[1], JSON.stringify(c, null, 2))
    ' "$stage/dist-node/sea.json"
    COPYFILE_DISABLE=1 tar -C "$stage" -czf "$out" dist-node
    rm -rf "$stage"
    echo "$out"
    ;;
  build)
    node_ffi="$(realpath "${2:?path to the s390x node-ffi binary}")"
    sed -i "s|\"NODE_FFI\"|\"$node_ffi\"|" dist-node/sea.json
    "$node_ffi" --build-sea dist-node/sea.json
    chmod 755 opencode
    ./opencode --version
    ;;
  *)
    echo "usage: $0 pack <out.tgz> | build <node-ffi>" >&2
    exit 2
    ;;
esac
