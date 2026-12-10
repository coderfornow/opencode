// The deep path keeps Vite, which runs under Bun where "undici" is a built-in, from leaving the import external.
import { Agent, fetch } from "undici/index.js"

// Node's fetch aborts a request that gets no response headers, or no body bytes, for five minutes, and ignores Bun's
// `timeout: false`. Clients that hold requests open for long-running work (session waits, event streams, plugin
// commands, shell calls) send them through an agent without those limits. A dispatcher from the npm package only works
// with that package's own fetch, not Node's bundled one.
const agent = new Agent({ headersTimeout: 0, bodyTimeout: 0 })

// SAFETY: undici's fetch implements the WHATWG fetch contract the generated client calls.
export const noTimeoutFetch = ((request: Parameters<typeof fetch>[0], init?: Parameters<typeof fetch>[1]) =>
  fetch(request, { ...init, dispatcher: agent })) as unknown as typeof globalThis.fetch
