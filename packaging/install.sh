#!/bin/sh
# Installs Chargectl @VERSION@ in /Applications, on an Apple silicon Mac with
# macOS 27 or later:
#
#   curl -fsSL https://github.com/tyldra/chargectl/releases/latest/download/install.sh | sh
#
# The release workflow fills in this release's version and the SHA-256 of its
# zip and the release certificate's SHA-1 (scripts/install-script.sh). The
# script downloads the zip, checks it against that SHA-256, the certificate it
# is signed with, its bundle identifier and version, then replaces the same or
# an older copy no package manager owns, never a newer one, and opens the app. Chargectl
# updates itself after that, and Settings › Uninstall Chargectl removes it.
# CHARGECTL_NO_OPEN=1 leaves the app closed.
set -eu

say() { printf 'chargectl install: %s\n' "$*" >&2; }
die() {
  say "$*"
  exit 1
}

main() {
  version='@VERSION@'
  sha256='@SHA256@'
  cert='@CERT@'
  base='@BASE@'
  id=com.tyldra.chargectl
  app=/Applications/Chargectl.app

  [ "$(uname -s)" = Darwin ] || die 'Chargectl runs only on macOS.'
  # 1 on Apple silicon, also in a Terminal running under Rosetta.
  [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" = 1 ] || die 'Chargectl needs an Apple silicon Mac.'
  macos=$(sw_vers -productVersion)
  [ "${macos%%.*}" -ge 27 ] || die "Chargectl needs macOS 27 or later; this Mac has $macos."
  [ "$(id -u)" -ne 0 ] || die 'Run this as yourself, without sudo.'
  for prefix in /opt/homebrew /usr/local; do
    [ ! -e "$prefix/Caskroom/chargectl" ] ||
      die 'Homebrew installed Chargectl here, so update it there: brew upgrade --cask tyldra/tools/chargectl'
  done
  if [ -e "$app" ]; then
    [ "$(plist "$app" CFBundleIdentifier)" = "$id" ] || die "$app is another app; nothing was changed."
    installed=$(plist "$app" CFBundleShortVersionString)
    ! newer "$installed" "$version" || die "Chargectl $installed is installed, newer than $version; nothing was changed."
  fi
  ! pgrep -xq Chargectl || die 'Chargectl is running. Quit it first, or update it from its Settings.'
  [ -w /Applications ] || die "This account can't add apps to /Applications. Sign in as an administrator, or use Homebrew."

  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  say "downloading Chargectl $version"
  curl -fsSL --retry 3 -o "$work/Chargectl.zip" "$base/Chargectl-$version.zip" || die 'The download failed; nothing was changed.'
  actual=$(shasum -a 256 "$work/Chargectl.zip" | cut -d ' ' -f 1)
  [ "$actual" = "$sha256" ] || die "The download doesn't match this release's checksum; nothing was changed."
  ditto -x -k "$work/Chargectl.zip" "$work/unpacked" || die "The zip doesn't unpack; nothing was changed."
  new="$work/unpacked/Chargectl.app"
  codesign --verify --deep --strict -R="identifier \"$id\" and certificate leaf = H\"$cert\"" "$new" 2>/dev/null ||
    die "The app isn't signed with Chargectl's release certificate; nothing was changed."
  [ "$(plist "$new" CFBundleIdentifier)" = "$id" ] && [ "$(plist "$new" CFBundleShortVersionString)" = "$version" ] ||
    die "The zip doesn't hold Chargectl $version; nothing was changed."

  # The old copy moves aside first and comes back if the new one can't go in.
  if [ -e "$app" ]; then
    mv "$app" "$work/previous.app" || die "The installed copy can't be moved; nothing was changed."
  fi
  if ! mv "$new" "$app"; then
    [ ! -e "$work/previous.app" ] || mv "$work/previous.app" "$app"
    die 'Chargectl could not be put in /Applications; the installed copy is unchanged.'
  fi
  say "installed Chargectl $version in /Applications"
  if [ "${CHARGECTL_NO_OPEN:-}" != 1 ]; then
    open "$app"
    say 'Chargectl is open in the menu bar; it asks once to install its helper.'
  fi
}

# newer <a> <b>: whether version a is newer than version b, comparing each
# dot-separated number.
newer() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    n = split(a, x, "."); m = split(b, y, "."); if (m > n) n = m
    for (i = 1; i <= n; i++) { if (x[i] + 0 > y[i] + 0) exit 0; if (x[i] + 0 < y[i] + 0) exit 1 }
    exit 1
  }'
}

# plist <app> <key>: a value from the app's Info.plist, or nothing.
plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null || true; }

# Called on the last line, so a download cut short runs nothing.
main "$@"
