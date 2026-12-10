#!/bin/bash
# Build + run Perfetto unit tests for trace_processor on s390x (BE bug finder).
set -uo pipefail
source /opt/rh/gcc-toolset-15/enable
export PATH=/work/perfetto/gn/out:$PATH
L=/work/perfetto/ut.log; exec >>"$L" 2>&1
ts(){ TZ=Asia/Kolkata date '+%F %T IST'; }
cd /work/perfetto/src
PSUM=$(sha256sum /work/stage7/perfetto-s390x.patch | cut -c1-12)
if [ "$(cat .patched)" != "$PSUM" ]; then git diff --name-only | xargs -r git checkout -q --; git apply /work/stage7/perfetto-s390x.patch && echo "$PSUM" > .patched; fi
echo "[$(ts)] ut build start"
ninja -C out/tp -j 14 perfetto_unittests || { echo "[$(ts)] UT BUILD FAILED"; exit 1; }
echo "[$(ts)] ut built"
out/tp/perfetto_unittests --gtest_brief=1 --gtest_filter='*BitVector*:*Dataframe*:*Bytecode*:*Interpreter*:*FlexVector*:*Slab*:*SqlBundle*:*Proto*Decoder*:*TraceProcessor*:*Sqlite*:*StringPool*:*Sorter*' > /work/perfetto/ut-tp.txt 2>&1
echo "[$(ts)] ut subset rc=$? $(grep -cE '^\[  FAILED' /work/perfetto/ut-tp.txt) failed lines"
out/tp/perfetto_unittests --gtest_brief=1 > /work/perfetto/ut-all.txt 2>&1
echo "[$(ts)] ut all rc=$? $(grep -E '^\[  (PASSED|FAILED)  \]' /work/perfetto/ut-all.txt | head -2 | tr '\n' ' ')"
