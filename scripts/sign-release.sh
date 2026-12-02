#!/usr/bin/env bash
# Signs a published Chargectl release for updates: writes its version and its
# zip's SHA-256 to feed/app.json and signs that file with the key in
# the maintainer's login Keychain (scripts/remote-config.swift).
#
#   ./scripts/sign-release.sh <version>
#
# Run it on the maintainer's Mac once the release is out, read the diff, and
# land feed/app.json and feed/app.json.sig by pull request. Until then no app
# offers or installs the release. To take a bad release back, put the previous
# version's entry back and sign again: a revert has an older "serial", which the
# app ignores.
#
# The zip counts only when it matches its published checksum and GitHub's
# attestation that this repository's release workflow built it from this tag.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ $# -eq 1 && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Usage: sign-release.sh <version>' >&2; exit 2; }
version=$1
repository=tyldra/chargectl
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
archive="Chargectl-$version.zip"
gh release download "v$version" --repo "$repository" --dir "$work" --pattern "$archive" --pattern "$archive.sha256"
(cd "$work" && shasum -a 256 --check --quiet "$archive.sha256")
gh attestation verify "$work/$archive" --repo "$repository" --source-ref "refs/tags/v$version" \
  --signer-workflow "$repository/.github/workflows/release.yml" >/dev/null
echo "sign-release: $archive was built by the release workflow from v$version"
sha256=$(cut -d' ' -f1 "$work/$archive.sha256")
jq --arg version "$version" --arg archive "$archive" --arg sha256 "$sha256" \
  '{serial: 0, app: "chargectl"} + . | .release = {version: $version, sha256: {($archive): $sha256}}' "$root/feed/app.json" >"$work/app.json"
cp "$work/app.json" "$root/feed/app.json"
swift "$root/scripts/remote-config.swift" sign "$root/feed/app.json"
key=$(sed -n 's/.*static let publicKey = "\(.*\)"$/\1/p' "$root/Shared/Remote/RemoteConfig.swift")
swift "$root/scripts/remote-config.swift" verify "$root/feed/app.json" "$key"
echo "sign-release: open a pull request with feed/app.json and feed/app.json.sig"
