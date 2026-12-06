#!/usr/bin/env bash
# Shared by the build, test and run scripts; source this file.
set -euo pipefail

# The toolchain CI and releases build with. The select-xcode and setup-xcodegen actions in
# .github/actions read these three lines, so keep each a plain assignment. Bump the Xcode
# version when the runner image gets a new Xcode; the xcode-27 image's readme in
# actions/runner-images lists the installed ones. The checksum is the SHA-256 of the
# release's xcodegen.zip.
CHARGECTL_XCODE_VERSION=27.2
CHARGECTL_XCODEGEN_VERSION=2.49.0
# shellcheck disable=SC2034 # Read by .github/actions/setup-xcodegen.
CHARGECTL_XCODEGEN_SHA256=ae5598b33a19ad1e23e775d6648f97375c3529c970905f489358a21055b65e53

CHARGECTL_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHARGECTL_DERIVED_DATA="${CHARGECTL_DERIVED_DATA:-${TMPDIR:-/tmp}/Chargectl-DerivedData}"
export CHARGECTL_ROOT CHARGECTL_DERIVED_DATA
xcode_version=$(xcodebuild -version | awk 'NR == 1 { print $2 }')
if [[ "$xcode_version" != 27.* ]]; then
  echo 'Select Xcode 27 before building Chargectl.' >&2
  exit 1
fi
# Another Xcode 27 or XcodeGen usually works, but CI may then build what you did not.
if [[ "$xcode_version" != "$CHARGECTL_XCODE_VERSION" ]]; then
  echo "Note: CI builds with Xcode $CHARGECTL_XCODE_VERSION; this is Xcode $xcode_version." >&2
fi
if command -v xcodegen >/dev/null; then
  xcodegen_version=$(xcodegen --version | awk '{ print $NF }')
  if [[ "$xcodegen_version" != "$CHARGECTL_XCODEGEN_VERSION" ]]; then
    echo "Note: CI generates the project with XcodeGen $CHARGECTL_XCODEGEN_VERSION; this is $xcodegen_version." >&2
  fi
fi
unset xcode_version xcodegen_version
