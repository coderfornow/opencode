const platforms = ["darwin", "linux", "win32"] as const

export type NodeTarget = ReturnType<typeof nodeTarget>

export function nodeTarget(platform: string, arch: string) {
  const s390x = platform === "linux" && arch === "s390x"
  if (!platforms.includes(platform as (typeof platforms)[number]) || (arch !== "arm64" && arch !== "x64" && !s390x)) {
    throw new Error(`Unsupported Node executable target: ${platform}-${arch}`)
  }

  const targetPlatform = platform as (typeof platforms)[number]
  const targetArch = arch as "arm64" | "x64" | "s390x"
  const nodePtyPackage = `@lydell/node-pty-${targetPlatform}-${targetArch}`
  // s390x has no file watcher or fff packages: the watcher turns itself off and search falls back to ripgrep.
  const parcelWatcherPackage = s390x
    ? undefined
    : `@parcel/watcher-${targetPlatform}-${targetArch}${targetPlatform === "linux" ? "-glibc" : ""}`
  const fffPackage = s390x
    ? undefined
    : `@ff-labs/fff-bin-${targetPlatform}-${targetArch}${targetPlatform === "linux" ? "-gnu" : ""}`
  const fffFfiPackage = s390x
    ? undefined
    : `@yuuang/ffi-rs-${targetPlatform}-${targetArch}${targetPlatform === "linux" ? "-gnu" : targetPlatform === "win32" ? "-msvc" : ""}`
  const opencodePtyAsset = targetPlatform === "win32" ? "opencode-pty/opencode-pty.exe" : "opencode-pty/opencode-pty"
  const ripgrepAsset = targetPlatform === "win32" ? "ripgrep/rg.exe" : "ripgrep/rg"

  return {
    platform: targetPlatform,
    arch: targetArch,
    nodePtyPackage,
    nodePtyEntryAsset: `${nodePtyPackage}/lib/index.js`,
    parcelWatcherPackage,
    parcelWatcherAsset: parcelWatcherPackage && `${parcelWatcherPackage}/watcher.node`,
    fffPackage,
    fffAsset:
      fffPackage &&
      `${fffPackage}/${targetPlatform === "darwin" ? "libfff_c.dylib" : targetPlatform === "win32" ? "fff_c.dll" : "libfff_c.so"}`,
    fffFfiPackage,
    fffFfiAsset:
      fffFfiPackage &&
      `${fffFfiPackage}/ffi-rs.${targetPlatform}-${targetArch}${targetPlatform === "linux" ? "-gnu" : targetPlatform === "win32" ? "-msvc" : ""}.node`,
    opencodePtyAsset,
    ripgrepAsset,
  }
}

export const photonWasmAsset = "@silvia-odwyer/photon-node/photon_rs_bg.wasm"
export const nodeExecArgv = ["--experimental-ffi", "--use-system-ca", "--disable-warning=ExperimentalWarning"] as const

export const attentionSoundAssets = [
  "@opencode/ui/audio/bip-bop-01.mp3",
  "@opencode/ui/audio/bip-bop-03.mp3",
  "@opencode/ui/audio/staplebops-06.mp3",
  "@opencode/ui/audio/nope-03.mp3",
  "@opencode/ui/audio/yup-01.mp3",
] as const
