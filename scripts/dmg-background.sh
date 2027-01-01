#!/usr/bin/env bash
# Draws what stands behind the icons in the disk image, at both screen densities, into
# packaging/dmg/background.tiff. Run it after a change to background.html. Needs macOS and Chrome.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
chrome=${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}
work=$(mktemp -d "${TMPDIR:-/tmp}/chargectl-dmg.XXXXXX")
trap 'rm -rf "$work"' EXIT
for scale in 1 2; do
  "$chrome" --headless=new --user-data-dir="$work/chrome" --allow-file-access-from-files --hide-scrollbars \
    --force-device-scale-factor="$scale" --window-size=1600,1000 --screenshot="$work/$scale.png" \
    "file://$root/packaging/dmg/background.html" 2>/dev/null
done
# Not with tiffutil: on macOS 27 it drops the density, and Finder then draws the picture twice as large.
cat >"$work/join.swift" <<'SWIFT'
import AppKit
import ImageIO
let paths = CommandLine.arguments
let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: paths[1]) as CFURL, "public.tiff" as CFString, 2, nil)!
for scale in [1, 2] {
  let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: paths[scale + 1]) as CFURL, nil)!
  let image = CGImageSourceCreateImageAtIndex(source, 0, nil)!
  CGImageDestinationAddImage(out, image, [
    kCGImagePropertyDPIWidth: 72 * scale, kCGImagePropertyDPIHeight: 72 * scale,
    kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFCompression: 5],
  ] as CFDictionary)
}
guard CGImageDestinationFinalize(out),
  NSImage(contentsOfFile: paths[1])?.representations.map({ $0.size.width }) == [1600, 1600]
else { fatalError("the two densities are not one picture") }
SWIFT
swift "$work/join.swift" "$root/packaging/dmg/background.tiff" "$work/1.png" "$work/2.png"
