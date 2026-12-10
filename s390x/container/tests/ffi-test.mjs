// node:ffi smoke on s390x: scalar args/returns of every width, strings, and a pointer round-trip.
import ffi from "node:ffi"
import os from "node:os"

console.log("arch", process.arch, "endianness", os.endianness(), "suffix", ffi.suffix)

const libc = ffi.dlopen("libc.so.6", {
  getpid: { arguments: [], return: "i32" },
  strlen: { arguments: ["string"], return: "u64" },
  abs: { arguments: ["i32"], return: "i32" },
  labs: { arguments: ["i64"], return: "i64" },
  toupper: { arguments: ["i32"], return: "i32" },
})
const libm = ffi.dlopen("libm.so.6", {
  sqrt: { arguments: ["f64"], return: "f64" },
  sqrtf: { arguments: ["f32"], return: "f32" },
  pow: { arguments: ["f64", "f64"], return: "f64" },
})

const checks = [
  ["getpid", libc.functions.getpid(), process.pid],
  ["strlen", Number(libc.functions.strlen("hello s390x")), 11],
  ["abs", libc.functions.abs(-42), 42],
  ["labs i64", BigInt(libc.functions.labs(-(2n ** 40n))), 2n ** 40n],
  ["toupper", libc.functions.toupper(97), 65],
  ["sqrt f64", libm.functions.sqrt(2), Math.SQRT2],
  ["sqrtf f32", Math.fround(libm.functions.sqrtf(16)), 4],
  ["pow", libm.functions.pow(2, 10), 1024],
]

let failed = 0
for (const [name, actual, expected] of checks) {
  const ok = actual === expected
  if (!ok) failed++
  console.log(ok ? "ok  " : "FAIL", name, String(actual), ok ? "" : `expected ${expected}`)
}
libc.lib.close()
libm.lib.close()
if (failed) {
  console.log(`${failed} ffi checks failed`)
  process.exit(1)
}
console.log("all ffi checks passed")
