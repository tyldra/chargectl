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
# The release counts only when it is published, not a draft or a prerelease. The zip counts
# only when it matches its published checksum and GitHub's attestation that this
# repository's release workflow built it from this tag. The script edits and signs a copy
# and checks it against the public key the app carries, so a failure leaves feed/app.json
# and its signature as they were.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ $# -eq 1 && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Usage: sign-release.sh <version>' >&2; exit 2; }
version=$1
repository=tyldra/chargectl
state=$(gh release view "v$version" --repo "$repository" --json isDraft,isPrerelease --jq '[.isDraft, .isPrerelease] | @tsv')
if [[ "$state" != $'false\tfalse' ]]; then
  echo "sign-release: v$version is a draft or a prerelease; only a published release installs unasked" >&2
  exit 1
fi
work=$(mktemp -d)
# In bash 3.2, an unset variable under set -u runs the EXIT trap with status 0, so the
# script would report success. It succeeds only once its last line has set passed=yes.
passed=no
finish() {
  rc=$?
  rm -rf "$work"
  [ "$passed" = yes ] || [ "$rc" -ne 0 ] || rc=1
  exit "$rc"
}
trap finish EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
archive="Chargectl-$version.zip"
gh release download "v$version" --repo "$repository" --dir "$work" --pattern "$archive" --pattern "$archive.sha256"
(cd "$work" && shasum -a 256 --check --quiet "$archive.sha256")
gh attestation verify "$work/$archive" --repo "$repository" --source-ref "refs/tags/v$version" \
  --signer-workflow "$repository/.github/workflows/release.yml" >/dev/null
echo "sign-release: $archive was built by the release workflow from v$version"
sha256=$(cut -d' ' -f1 "$work/$archive.sha256")
jq --arg version "$version" --arg archive "$archive" --arg sha256 "$sha256" \
  '{serial: 0, app: "chargectl"} + . | .release = {version: $version, sha256: {($archive): $sha256}}' "$root/feed/app.json" >"$work/app.json"
swift "$root/scripts/remote-config.swift" sign "$work/app.json"
key=$(sed -n 's/.*static let publicKey = "\(.*\)"$/\1/p' "$root/Shared/Remote/RemoteConfig.swift")
if [[ -z "$key" ]]; then
  echo 'sign-release: no publicKey in Shared/Remote/RemoteConfig.swift' >&2
  exit 1
fi
swift "$root/scripts/remote-config.swift" verify "$work/app.json" "$key"
cp "$work/app.json" "$root/feed/app.json"
cp "$work/app.json.sig" "$root/feed/app.json.sig"
echo "sign-release: open a pull request with feed/app.json and feed/app.json.sig"
passed=yes
