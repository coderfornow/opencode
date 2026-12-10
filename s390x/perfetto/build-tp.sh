#!/bin/bash
# Stage 7: trace_processor_shell (Perfetto v59.2 + protobuf v36.1, BE fixes) and perfetto-mcp-rs on s390x.
set -euo pipefail
W=/work/perfetto; L=$W/build.log; S=/work/stage7
mkdir -p "$W"; exec >>"$L" 2>&1
ts(){ TZ=Asia/Kolkata date '+%F %T IST'; }
log(){ echo "[$(ts)] $*"; }
trap 'log "FAILED at line $LINENO (rc=$?)"' ERR
log "start $(uname -m) nproc=$(nproc)"

if [ ! -e "$W/.deps" ]; then
  dnf install -y -q gcc-toolset-13 git ninja-build python3 xz unzip zlib-devel >/dev/null || \
    { dnf install -y -q gcc-toolset-13 git python3 python3-pip xz unzip >/dev/null; pip3 install -q ninja; }
  touch "$W/.deps"; log "deps ok"
fi
# gcc 13.3 s390x ICEs (extract_insn, strict_low_part) on upb at -O3; prefer toolset 14+.
for v in 15 14; do [ -e /opt/rh/gcc-toolset-$v/enable ] || dnf install -y -q gcc-toolset-$v >/dev/null 2>&1 || true; done
for v in 15 14 13; do [ -e /opt/rh/gcc-toolset-$v/enable ] && { source /opt/rh/gcc-toolset-$v/enable; break; }; done
export CC=gcc CXX=g++ AR=ar
log "gcc: $(gcc --version | head -1); ninja $(ninja --version)"

GNREV=127dd2a6d582528d6d61c4d838dc17385ef31abd  # pinned by perfetto v59.2 install-build-deps
if [ ! -e "$W/gn/.rev-$GNREV" ]; then
  rm -rf "$W/gn"; git clone -q https://gn.googlesource.com/gn "$W/gn"; git -C "$W/gn" checkout -q $GNREV
  (cd "$W/gn" && CXXFLAGS="-Wno-error -Wno-comment" python3 build/gen.py --allow-warnings && ninja -C out gn | tail -3); touch "$W/gn/.rev-$GNREV"
  log "gn built"
fi
export PATH=$W/gn/out:$PATH

[ -d "$W/src/.git" ] || git clone -q --depth 1 --branch v59.2 https://github.com/google/perfetto.git "$W/src"
cd "$W/src"
PSUM=$(sha256sum "$S/perfetto-s390x.patch" | cut -c1-12)
if [ "$(cat .patched 2>/dev/null)" != "$PSUM" ]; then
  git diff --name-only | xargs -r git checkout -q --
  git apply "$S/perfetto-s390x.patch"; echo "$PSUM" > .patched; log "patch $PSUM applied"
fi
if [ ! -e .deps-ok ]; then
  python3 tools/install-build-deps --no-toolchain --no-dev-tools
  touch .deps-ok
fi
log "protobuf pin: $(git -C buildtools/protobuf rev-parse HEAD) $(git -C buildtools/protobuf describe --tags 2>/dev/null || true)"

gn gen out/tp --args='is_debug=false is_clang=false cc="gcc" cxx="g++" enable_perfetto_ui=false skip_buildtools_check=true'
log "ninja start"
ninja -C out/tp -j 14 trace_processor_shell protoc
log "built: $(file -b out/tp/trace_processor_shell | cut -c1-80)"
out/tp/trace_processor_shell --version | head -2 | sed "s/^/[tp] /"
out/tp/protoc --version | sed "s/^/[protoc] /"

export CARGO_HOME=/work/tools/cargo RUSTUP_HOME=/work/tools/rustup; export PATH=/work/tools/cargo/bin:$PATH
rm -rf "$W/mcp-rs"; mkdir -p "$W/mcp-rs"; tar -xzf "$S/perfetto-mcp-rs.tgz" -C "$W/mcp-rs"
cd "$W/mcp-rs/perfetto-mcp-rs"
log "cargo $(cargo --version)"
PROTOC="$W/src/out/tp/protoc" cargo build --release -q
mkdir -p /work/bin-perfetto
cp "$W/src/out/tp/trace_processor_shell" target/release/perfetto-mcp-rs /work/bin-perfetto/
log "DONE: $(ls -la /work/bin-perfetto | tail -n +2 | awk '{print $5, $9}' | tr '\n' ' ')"
