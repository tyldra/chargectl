#!/usr/bin/env bash
# Signs a published Chargectl release for updates: writes its version and its
# zip's SHA-256 to app.json and signs that file.
#
#   ./scripts/sign-release.sh <version> [app.json]
#
# The release workflow's feed job runs it once the maintainer approves the run,
# with the key from the feed environment (FEED_SIGNING_KEY), and pushes the
# result to the feed branch, where apps read it. Until then no app offers or
# installs the release. On the maintainer's Mac it signs with the key in the
# login Keychain (scripts/remote-config.swift): to take a bad release back, run
# it with the previous version on a checkout of the feed branch and push; a
# revert has an older "serial", which the app ignores. The file defaults to
# feed/app.json, the copy versions up to 0.4.0 read.
#
# The release counts only when it is published, not a draft or a prerelease. The zip counts
# only when it matches its published checksum and GitHub's attestation that this
# repository's release workflow built it from this tag. The script edits and signs a copy
# and checks it against the public key the app carries, so a failure leaves feed/app.json
# and its signature as they were.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ ($# -eq 1 || $# -eq 2) && $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Usage: sign-release.sh <version> [app.json]' >&2; exit 2; }
version=$1
feed=${2:-$root/feed/app.json}
[[ -f $feed ]] || { echo "sign-release: no file at $feed" >&2; exit 1; }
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
key=$(sed -n 's/.*static let publicKey = "\(.*\)"$/\1/p' "$root/Shared/Remote/RemoteConfig.swift")
if [[ -z "$key" ]]; then
  echo 'sign-release: no publicKey in Shared/Remote/RemoteConfig.swift' >&2
  exit 1
fi
# On the release workflow's Linux runner FEED_SIGNING_KEY comes from the feed
# environment, and OpenSSL signs exactly as remote-config.swift does: "serial"
# one higher, then an Ed25519 signature over the exact bytes, base64 in .sig.
sign_with_openssl() {
  jq '.serial += 1' "$work/app.json" >"$work/raised.json"
  mv "$work/raised.json" "$work/app.json"
  (
    umask 077
    # PKCS#8 header for a raw Ed25519 private key, then the 32 key bytes.
    perl -MMIME::Base64 -e '$k = decode_base64($ENV{FEED_SIGNING_KEY}); length($k) == 32 or exit 1;
      print pack("H*", "302e020100300506032b657004220420"), $k' >"$work/key.der"
  ) || { echo 'sign-release: FEED_SIGNING_KEY is not a base64 Ed25519 key' >&2; exit 1; }
  public=$(openssl pkey -inform DER -in "$work/key.der" -pubout -outform DER | tail -c 32 | base64)
  if [[ $public != "$key" ]]; then
    echo 'sign-release: FEED_SIGNING_KEY is not the key the app carries' >&2
    exit 1
  fi
  openssl pkeyutl -sign -keyform DER -inkey "$work/key.der" -rawin -in "$work/app.json" |
    base64 | tr -d '\n' >"$work/app.json.sig"
  echo >>"$work/app.json.sig"
  rm -f "$work/key.der"
}
archive="Chargectl-$version.zip"
# One SHA256SUMS for the whole release; up to 0.3.12 the zip has a .sha256 beside it instead.
gh release download "v$version" --repo "$repository" --dir "$work" \
  --pattern "$archive" --pattern "$archive.sha256" --pattern SHA256SUMS
sums=SHA256SUMS
[[ -f $work/$sums ]] || sums="$archive.sha256"
(cd "$work" && awk -v name="$archive" '$2 == name' "$sums" | shasum -a 256 --check --quiet -)
gh attestation verify "$work/$archive" --repo "$repository" --source-ref "refs/tags/v$version" \
  --signer-workflow "$repository/.github/workflows/release.yml" >/dev/null
echo "sign-release: $archive was built by the release workflow from v$version"
sha256=$(shasum -a 256 "$work/$archive" | cut -d' ' -f1)
jq --arg version "$version" --arg archive "$archive" --arg sha256 "$sha256" \
  '{serial: 0, app: "chargectl"} + . | .release = {version: $version, sha256: {($archive): $sha256}}' "$feed" >"$work/app.json"
if [[ -n ${FEED_SIGNING_KEY:-} ]]; then
  sign_with_openssl
else
  swift "$root/scripts/remote-config.swift" sign "$work/app.json"
  swift "$root/scripts/remote-config.swift" verify "$work/app.json" "$key"
fi
cp "$work/app.json" "$feed"
cp "$work/app.json.sig" "$feed.sig"
echo "sign-release: signed v$version into $feed"
passed=yes
