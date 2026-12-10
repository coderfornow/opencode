import { createHash } from "node:crypto"
import { copyFile, mkdir, readFile, stat } from "node:fs/promises"
import path from "node:path"
import { fileURLToPath } from "node:url"
import { getNodeAssets } from "@opentui/core/node-assets"
import { attentionSoundAssets, type NodeTarget, photonWasmAsset } from "../src/node/target"
import { collectFiles } from "./files"
import { resolveOpencodePty } from "./opencode-pty"
import { resolveRipgrep } from "./ripgrep"

const dir = path.resolve(import.meta.dirname, "..")

// Bun's compiler discovers file imports and embeds them in its virtual filesystem. Vite only bundles the JavaScript
// portion of the Node executable, while SEA embeds only the assets explicitly listed in its build configuration.
// Collect and stage those files under stable keys so the SEA prelude can extract them to real paths at startup;
// native addons, helper executables, and other path-based consumers cannot use assets directly from SEA memory.
export type NodeAsset = {
  readonly key: string
  readonly source: string
}

export async function collectNodeAssets(target: NodeTarget) {
  const opencodePty = await resolveOpencodePty({
    platform: target.platform,
    arch: target.arch,
    ...(target.platform === "linux" ? { libc: "glibc" as const } : {}),
  })
  const ripgrep = await resolveRipgrep({ os: target.platform, arch: target.arch })
  const assets: NodeAsset[] = [
    ...(target.arch === "s390x"
      ? s390xOpentui()
      : getNodeAssets({
          platform: target.platform,
          arch: target.arch,
          ...(target.platform === "linux" ? { libc: "glibc" as const } : {}),
        })),
    ...[
      [target.parcelWatcherAsset, target.parcelWatcherPackage],
      [target.fffAsset, target.fffPackage],
      [target.fffFfiAsset, target.fffFfiPackage],
    ].flatMap(([key, name]) => (key && name ? [{ key, source: fileURLToPath(import.meta.resolve(name)) }] : [])),
    {
      key: photonWasmAsset,
      source: fileURLToPath(import.meta.resolve(photonWasmAsset)),
    },
    ...attentionSoundAssets.map((key) => ({
      key,
      source: path.resolve(dir, "../ui/src/assets/audio", path.basename(key)),
    })),
    ...(opencodePty && target.opencodePtyAsset ? [{ key: target.opencodePtyAsset, source: opencodePty.source }] : []),
    ...(ripgrep ? [{ key: target.ripgrepAsset, source: ripgrep.path }] : []),
    ...(target.arch === "s390x" ? await s390xNodePty(target) : await nodePty(target)),
  ]
  const unique = [...new Map(assets.map((asset) => [asset.key, asset])).values()]
  await Promise.all(unique.map((asset) => stat(asset.source)))
  return unique
}

async function nodePty(target: NodeTarget) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.resolve(target.nodePtyPackage))), "..")
  return (await collectFiles(root))
    .filter((relative) => !relative.endsWith(".map") && !relative.endsWith(".pdb"))
    .map((relative) => ({ key: `${target.nodePtyPackage}/${relative}`, source: path.join(root, relative) }))
}

// s390x has no npm packages for OpenTUI or node-pty. Builds made on the machine (see docs/s390x.md) come in through
// these variables and are staged under the keys the runtime already looks for; a build without them ships without
// the TUI or the node-pty terminal, which agent runs don't use.
function s390xOpentui() {
  const source = process.env.OPENCODE_S390X_OPENTUI_LIB
  return source ? [{ key: "@opentui/core-linux-s390x/libopentui.so", source: path.resolve(source) }] : []
}

// A node-pty package directory built from source: keep its JavaScript and the built addon, not the build tree.
async function s390xNodePty(target: NodeTarget) {
  const source = process.env.OPENCODE_S390X_NODE_PTY_DIR
  if (!source) return []
  const root = path.resolve(source)
  return (await collectFiles(root))
    .filter(
      (relative) =>
        relative === "package.json" ||
        relative.startsWith(`lib${path.sep}`) ||
        (path.dirname(relative) === path.join("build", "Release") && !relative.endsWith(".map")),
    )
    .filter((relative) => !relative.includes(`${path.sep}test${path.sep}`) && !relative.endsWith(".test.js"))
    .map((relative) => ({ key: `${target.nodePtyPackage}/${relative}`, source: path.join(root, relative) }))
}

export async function hashNodeAssets(assets: readonly NodeAsset[]) {
  const hash = createHash("sha256")
  for (const asset of assets.toSorted((left, right) => left.key.localeCompare(right.key))) {
    hash.update(asset.key)
    hash.update(await readFile(asset.source))
  }
  return hash.digest("hex").slice(0, 16)
}

export async function copyNodeAssets(assets: readonly NodeAsset[]) {
  const root = path.join(dir, "dist-node", "assets")
  await Promise.all(
    assets.map(async (asset) => {
      const target = path.join(root, asset.key)
      await mkdir(path.dirname(target), { recursive: true })
      await copyFile(asset.source, target)
    }),
  )
}

export async function seaAssetMap() {
  const root = path.join(dir, "dist-node", "assets")
  return Object.fromEntries(
    (await collectFiles(root)).map((key) => [key.replaceAll(path.sep, "/"), path.join(root, key)]),
  )
}
