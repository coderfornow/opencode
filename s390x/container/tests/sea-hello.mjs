import { getAsset, isSea } from "node:sea"
import os from "node:os"

const asset = new TextDecoder().decode(getAsset("asset.txt"))
console.log(JSON.stringify({ isSea: isSea(), arch: process.arch, endianness: os.endianness(), asset: asset.trim() }))
if (!isSea() || !asset.includes("big-endian check")) process.exit(1)
