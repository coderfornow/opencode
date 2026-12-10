# opencode on Linux s390x (IBM Z)

Fork build. opencode runs on s390x as a Node single-executable application (SEA): Bun has no s390x build, so
`bun build --compile` is not an option there. The JavaScript bundle is built on an x64 or arm64 host; only the native
pieces are built on s390x.

## Layout

| Path | Contents |
|---|---|
| `container/Containerfile` | UBI 9.7 build image: Node 26.4.0 with `node:ffi` (`--shared-ffi`, static libffi 3.5.2), OpenTUI 0.9.13 `libopentui.so`, `opencode-pty` (Ghostty `39b07b2b`, Zig 0.17.1), node-pty from source |
| `container/patches/` | OpenTUI s390x target, big-endian scene-style and libc++ fixes, test fixes; process-daemon Ghostty 0.17 FFI patches |
| `container/tests/` | Smoke tests for `node:ffi`, SEA, the OpenTUI render and node-pty |
| `perfetto/` | Perfetto v59.2 big-endian patch, plus build scripts for `trace_processor_shell` (protobuf v36.1) and `perfetto-mcp-rs` |
| `scripts/sea-on-z.sh` | Moves the `build:node` output to s390x and generates the SEA there |
| `scripts/run-container.sh` | Runtime container with the binary, config, data and work directories on host mounts |
| `scripts/zstage.sh` | Staged end-to-end checks: start-up, one prompt, built-in tools, sessions, a run past 300 s |
| `scripts/agent-setup.sh` | Installs AGENTS.md, skills and permission rules into the runtime container's config |

Prebuilt binaries (opencode, the `--shared-ffi` Node, `libopentui.so`, `opencode-pty`, node-pty) are attached to this
fork's releases.

## Build the native pieces (on s390x)

```sh
s390x/container/prepare-context.sh "$PWD"
podman build --format docker -t opencode-s390x-build s390x/container
podman run --init ...   # a reaping PID 1 is required for the daemon's pipe tests
```

Build on UBI 9.7 (glibc 2.34). The binaries also run on RHEL 10; a build on UBI 10 does not run on RHEL 9.

## Assemble the SEA (on the x64/arm64 host)

```sh
OPENCODE_TARGET=linux-s390x \
OPENCODE_NODE_EXECUTABLE_LINUX_S390X=/path/to/node-ffi/bin/node \
OPENCODE_S390X_PTY_BIN=/path/to/opencode-pty \
OPENCODE_S390X_NODE_PTY_DIR=/path/to/node-pty \
OPENCODE_S390X_OPENTUI_LIB=/path/to/libopentui.so \
bun run --cwd packages/cli build:node
```

ripgrep 16.0.0 ships an official s390x build and is embedded as on other targets.

Run the final `--build-sea` step on s390x. A little-endian host's Node writes the target's `.init_array` pointers
in its own byte order, and the binary then segfaults in `__libc_start_main` before any JavaScript runs. Copy
`dist-node/` (the bundle, `assets/` and `sea.json`, with asset paths made relative and `executable` pointing at
the s390x `node-ffi`) to Z and run `node --build-sea dist-node/sea.json` there. `scripts/sea-on-z.sh` does this.

## Perfetto (trace_processor_shell and perfetto-mcp-rs)

`perfetto/perfetto-s390x.patch` applies to Perfetto v59.2. The scripts expect it, together with a
`perfetto-mcp-rs.tgz` source tarball, in `/work/stage7`. The key big-endian fixes are:

- `FlatHashMap` SWAR `Group` byte order. Without it, lookups miss on big-endian.
- `MurmurHashBytes` reads words as little-endian, so hashes and stdlib include order match x86.

Validation: a synthetic trace queried through `trace_processor_shell` and through perfetto-mcp-rs (via opencode's MCP
client) gives output byte-identical to x86. Not supported on big-endian: Arrow export, the tracing SDK shared ring
buffer, and `traced_probes` ftrace parsing. None of them is on the query path.

## Known gaps

- `@ff-labs/fff`, `@parcel/watcher` and iroh have no s390x builds and are left out. opencode falls back to ripgrep and
  runs without file watching.
- No desktop (Electron) and no Nix build.
- Bun does not run on s390x, so `bun test` stays on the build host. Verify on s390x through the built binary.
