#!/usr/bin/env bash
# Prints the GitHub release notes for a version from its CHANGELOG.md section: the summary,
# Action needed, the changes under release headings, install steps, what the release
# workflow tested, how to verify the download and a link to the full diff. Fails when the
# section is missing, or when a version after 0.3.12 does not start its changes with an
# Action needed heading, or has more than one entry and no bold summary sentence first.
#
#   ./scripts/release-notes.sh <version>
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
changelog="$root/CHANGELOG.md"
repo=https://github.com/tyldra/chargectl
if [[ $# -ne 1 ]]; then
  echo 'Usage: release-notes.sh <version>' >&2
  exit 2
fi
version=$1
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "release-notes.sh: not MAJOR.MINOR.PATCH: $version" >&2
  exit 2
fi
# Releases after 0.6.0 have no version in their file names.
after_0_6_0() {
  local major minor patch
  IFS=. read -r major minor patch <<<"$1"
  ((major > 0 || minor > 6 || (minor == 6 && patch > 0)))
}
name=Chargectl
if ! after_0_6_0 "$version"; then name="Chargectl-$version"; fi
zip="$name.zip"

# The version's section, with Keep a Changelog's headings renamed for readers.
section=$(awk -v heading="## [$version]" '
  index($0, heading) == 1 { take = 1; next }
  take && (/^## \[/ || /^\[[^]]+\]: /) { exit }
  !take { next }
  /^### Action needed/ { print "## Action needed"; next }
  /^### Highlights/ { print "## Highlights"; next }
  /^### Added/      { print "## New features"; next }
  /^### Changed/    { print "## Changes"; next }
  /^### Deprecated/ { print "## Deprecated"; next }
  /^### Removed/    { print "## Removed"; next }
  /^### Fixed/      { print "## Bug fixes"; next }
  /^### Security/   { print "## Security"; next }
  { print }' "$changelog")
if [[ -z "${section//[[:space:]]/}" ]]; then
  echo "release-notes.sh: CHANGELOG.md has no section for $version" >&2
  exit 1
fi
# Action needed came back after 0.3.12; the sections before it stay as published.
after_0_3_12() {
  local major minor patch
  IFS=. read -r major minor patch <<<"$1"
  ((major > 0 || minor > 3 || (minor == 3 && patch > 12)))
}
if after_0_3_12 "$version" && [[ "$(grep -m1 '^##' <<<"$section")" != '## Action needed' ]]; then
  echo "release-notes.sh: the $version section in CHANGELOG.md must start its changes with ### Action needed" >&2
  echo '("None. This release needs no changes from you." when there is nothing to do)' >&2
  exit 1
fi
# Releases after 0.5.1 have a disk image.
after_0_5_1() {
  local major minor patch
  IFS=. read -r major minor patch <<<"$1"
  ((major > 0 || minor > 5 || (minor == 5 && patch > 1)))
}
file=$zip
by_hand="download [\`$zip\`]($repo/releases/download/v$version/$zip), unzip it and move Chargectl to
Applications."
tested='this zip'
if after_0_5_1 "$version"; then
  file="$name.dmg"
  by_hand="download [\`$file\`]($repo/releases/download/v$version/$file), open it and drag Chargectl into
Applications."
  tested='the zip and the disk image'
fi
# A release with more than one entry opens with one bold sentence that sums it up.
if after_0_3_12 "$version"; then
  # "None. This release needs no changes from you." under Action needed is not an entry.
  entries=$(grep '^- ' <<<"$section" | grep -cv '^- None\. This release needs no changes' || true)
  first=$(sed -n '/[^[:space:]]/{p;q;}' <<<"$section")
  if [[ $entries -gt 1 && ! "$first" =~ ^\*\*.+\*\*$ ]]; then
    echo "release-notes.sh: the $version section in CHANGELOG.md has $entries entries and must open with a one-sentence summary in bold" >&2
    exit 1
  fi
fi
# The compare link at the bottom of CHANGELOG.md; the first release has none.
compare=$(sed -n "s/^\[$version\]: \(.*\/compare\/.*\)$/\1/p" "$changelog")
if [[ -n "$compare" ]]; then
  footer="**Full changelog:** [${compare##*/}]($compare)"
else
  footer="**Full history:** [commits up to v$version]($repo/commits/v$version)"
fi
# Releases after 0.3.12 list every file in SHA256SUMS; older ones have a checksum per zip.
if after_0_3_12 "$version"; then
  verify="Each release has SHA-256 checksums in \`SHA256SUMS\` and build provenance attestations
signed by its release workflow. In the folder with the download:

\`\`\`sh
shasum -a 256 --check --ignore-missing SHA256SUMS
gh attestation verify $file --repo tyldra/chargectl \\
  --signer-workflow tyldra/chargectl/.github/workflows/release.yml
\`\`\`"
else
  verify="Each release has a SHA-256 checksum and a build provenance attestation from GitHub
Actions:

\`\`\`sh
shasum -a 256 -c $zip.sha256
gh attestation verify $zip --repo tyldra/chargectl
\`\`\`"
fi

# GitHub shows every line break in release notes, so wrapped paragraphs and list items are
# joined into single lines. Code blocks and HTML are left as they are.
unwrap() {
  awk '
    function flush() { if (buffer != "") print buffer; buffer = "" }
    /^```/ { flush(); fence = !fence; print; next }
    fence { print; next }
    /^$/ || /^#/ || /^</ { flush(); print; next }
    /^- / { flush(); buffer = $0; next }
    /^  +[^ ]/ && buffer != "" { sub(/^ +/, ""); buffer = buffer " " $0; next }
    buffer != "" { buffer = buffer " " $0; next }
    { buffer = $0 }
    END { flush() }'
}

{
printf '%s\n' "$section" | sed -e '/./,$!d' | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'
cat <<NOTES

## Install or update

With Homebrew:

\`\`\`sh
brew install --cask tyldra/tools/chargectl
\`\`\`

To install by hand, $by_hand

Already installed? Chargectl updates itself (**Settings › Updates**). A copy from Homebrew can also update with \`brew update && brew upgrade --cask tyldra/tools/chargectl\`.

Requires an Apple silicon MacBook on macOS 27 or later.

<details>
<summary>Opening a downloaded copy</summary>

<br>

Chargectl is signed with its own certificate, not an Apple developer one, and is not
notarized, so macOS blocks the first launch of a downloaded copy. Open it once, then choose **Open Anyway** in System Settings › Privacy &
Security. Copies installed with Homebrew open normally.

</details>

<details>
<summary>What was tested</summary>

<br>

Before publishing, the release workflow tested $tested on a GitHub macOS runner. It
unpacked the zip as Homebrew and Archive Utility do and checked that the app, its helper and its
widgets are signed with Chargectl's certificate, built for Apple silicon and carry version
$version. Then it installed the zip through the Homebrew cask, opened the app, and
uninstalled it with \`--zap\`, checking that nothing was left. It did not install the helper
or limit charging: that needs an administrator's approval and a Mac with a battery.

</details>

<details>
<summary>Verifying the download</summary>

<br>

$verify

</details>

$footer
NOTES
} | unwrap
