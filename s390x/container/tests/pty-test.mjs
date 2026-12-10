// node-pty on s390x: spawn a shell, read output, resize, and exit.
import { createRequire } from "node:module"

const pty = createRequire(import.meta.url)("node-pty")
const proc = pty.spawn("/bin/sh", ["-c", "echo hello-pty; uname -m; stty size; sleep 0.3; stty size"], {
  name: "xterm-256color",
  cols: 80,
  rows: 24,
})
let out = ""
proc.onData((data) => (out += data))
setTimeout(() => proc.resize(100, 40), 100)
proc.onExit(({ exitCode }) => {
  console.log(JSON.stringify(out))
  const ok = exitCode === 0 && out.includes("hello-pty") && out.includes("s390x") && out.includes("40 100")
  console.log(ok ? "pty test passed" : `pty test FAILED (exit ${exitCode})`)
  process.exit(ok ? 0 : 1)
})
