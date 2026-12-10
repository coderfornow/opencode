#!/usr/bin/env bash
# Give the runtime container the same agent setup as other machines: AGENTS.md, skills and permission rules.
# Runs on the host. Idempotent; the rest of opencode.jsonc is left as it is.
# Usage: agent-setup.sh <setup-dir> [container] [host-dir]
#   setup-dir holds AGENTS.md, permissions.json, skills.txt ("<name> <path-relative-to-setup-dir>" per line, # comments)
#   and, optionally, memory/*.md.
# Provider credentials are never handled here: put them in the container yourself.
set -euo pipefail
A=$(cd "${1:?usage: agent-setup.sh <setup-dir> [container] [host-dir]}" && pwd)
ctr=${2:-opencode-z}
C=${3:-$HOME/opencode-s390x}/config
for f in AGENTS.md permissions.json skills.txt; do [ -f "$A/$f" ] || { echo "missing $A/$f" >&2; exit 1; }; done

install -m 644 "$A/AGENTS.md" "$C/AGENTS.md"
if [ -d "$A/memory" ]; then mkdir -p "$C/memory" && cp -p "$A"/memory/*.md "$C/memory/"; fi

# Build the new skills directory beside the old one and swap, so a failed copy leaves the old set in place.
rm -rf "$C/skills.new" && mkdir -p "$C/skills.new"
grep -v '^#' "$A/skills.txt" | while read -r name src; do
  [ -n "$name" ] || continue
  [ -f "$A/$src/SKILL.md" ] || { echo "skill $name: no SKILL.md at $A/$src" >&2; exit 1; }
  cp -rL "$A/$src" "$C/skills.new/$name"
done
rm -rf "$C/skills.old"
if [ -d "$C/skills" ]; then mv "$C/skills" "$C/skills.old"; fi
mv "$C/skills.new" "$C/skills" && rm -rf "$C/skills.old"

# Replace the permission rules as a whole. opencode.jsonc must be plain JSON (no comments) for this merge.
[ -f "$C/opencode.jsonc.bak" ] || cp -p "$C/opencode.jsonc" "$C/opencode.jsonc.bak"
python3 - "$C/opencode.jsonc" "$A/permissions.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
cfg["permissions"] = json.load(open(sys.argv[2]))
with open(sys.argv[1], "w") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
PY

echo "AGENTS.md, $(ls "$C/skills" | wc -l) skills, $(ls "$C/memory" 2>/dev/null | wc -l) memory files"
podman exec "$ctr" bash -c 'cd /work && opencode --version && timeout 90 opencode mcp list' || true
