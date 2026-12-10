// Headless OpenTUI render through node:ffi with the s390x native library (OPENTUI_LIB_PATH).
// Exercises struct marshalling, colours and wide/Unicode text on a big-endian host.
import os from "node:os"
import { BoxRenderable, TextRenderable } from "@opentui/core"
import { createTestRenderer } from "@opentui/core/testing"

console.log("arch", process.arch, "endianness", os.endianness())
const setup = await createTestRenderer({ width: 40, height: 6 })
const box = new BoxRenderable(setup.renderer, { id: "box", width: 32, height: 4, border: true, title: "s390x" })
box.add(new TextRenderable(setup.renderer, { id: "text", content: "hello Z ✓ 漢字 é", fg: "#ff8000" }))
setup.renderer.root.add(box)
await setup.renderOnce()

const frame = setup.captureCharFrame()
console.log(frame)
const spans = setup.captureSpans()
console.log("spans:", JSON.stringify(spans).slice(0, 2000))
console.log("stats:", JSON.stringify(setup.getNativeStats()))

const expected = ["hello Z", "s390x", "漢字"]
const missing = expected.filter((text) => !frame.includes(text))
setup.renderer.destroy()
if (missing.length) {
  console.log("FAIL missing in frame:", missing)
  process.exit(1)
}
console.log("opentui smoke passed (verify the colour values in spans: fg should be ~ r=1, g=0.5, b=0)")
process.exit(0)
