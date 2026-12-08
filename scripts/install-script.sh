#!/usr/bin/env bash
# Prints install.sh for a Chargectl release: packaging/install.sh with the
# version, the SHA-256 of Chargectl-<version>.zip and the release certificate's
# SHA-1 (RELEASE_CERTIFICATE_SHA1, set in release.yml) filled in. The release
# workflow publishes it, and releases/latest/download/install.sh serves the
# newest one.
#
#   ./scripts/install-script.sh <version> <sha256 of Chargectl-<version>.zip> [base-url]
#
# base-url replaces the release's download folder, for the end-to-end test,
# which serves the zip itself.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ $# -lt 2 || $# -gt 3 ]]; then
  echo 'Usage: install-script.sh <version> <sha256> [base-url]' >&2
  exit 2
fi
version=$1
sha256=$2
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "install-script.sh: bad version: $version" >&2; exit 2; }
[[ "$sha256" =~ ^[0-9a-f]{64}$ ]] || { echo "install-script.sh: bad SHA-256: $sha256" >&2; exit 2; }
cert=${RELEASE_CERTIFICATE_SHA1:-}
[[ "$cert" =~ ^[0-9A-F]{40}$ ]] || { echo "install-script.sh: RELEASE_CERTIFICATE_SHA1 is not a certificate SHA-1: '$cert'" >&2; exit 2; }
base=${3:-https://github.com/tyldra/chargectl/releases/download/v$version}
[[ "$base" != *[\|\'\\]* ]] || { echo "install-script.sh: bad base URL: $base" >&2; exit 2; }

script=$(sed -e "s|@VERSION@|$version|g" -e "s|@SHA256@|$sha256|g" -e "s|@CERT@|$cert|g" -e "s|@BASE@|$base|g" "$root/packaging/install.sh")
if grep -n '@[A-Z0-9_]*@' <<<"$script" >&2; then
  echo 'install-script.sh: placeholders left' >&2
  exit 1
fi
printf '%s\n' "$script"
