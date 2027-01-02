#!/usr/bin/env bash
# Removes everything Chargectl added to this Mac. Same result as Settings › Uninstall
# Chargectl…. Stopping the service makes it reconnect wall power before it exits.
# The project folder itself is left alone.
set -euo pipefail
id=com.tyldra.chargectl
label=$id.daemon
app=/Applications/Chargectl.app

sudo -v
pkill -x Chargectl 2>/dev/null || true

# Hand charging back to macOS before anything goes: a helper that was not running could not do it
# when it stopped. Root's own copies of the helper come first; the one in the app belongs to the
# user, so root runs it only when there is no other. Status 1 means wall power may still be cut:
# the helper starts again and nothing is removed. A helper that cannot run does not block the
# removal. The same steps as HelperInstall.restoreCommand and restartCommand. One root shell runs
# them, because sudo itself also ends with 1 when it cannot start a program.
# shellcheck disable=SC2016 # The root shell expands these.
sudo sh -c '
  label=$1 plist=$2 message=$3
  shift 3
  launchctl bootout "system/$label" 2>/dev/null
  for helper in "$@"; do
    [ -x "$helper" ] || continue
    "$helper" --restore 2>/dev/null
    [ $? -eq 1 ] || break
    printf "%s\n" "$message" >&2
    if [ -f "$plist" ]; then
      launchctl enable "system/$label"
      # launchd refuses for a moment after bootout.
      for attempt in 1 2 3 4 5; do launchctl bootstrap system "$plist" 2>/dev/null && break; sleep 1; done
    fi
    exit 1
  done
  exit 0
' chargectl-restore "$label" "/Library/LaunchDaemons/$label.plist" \
  'Wall power could not be reconnected, so nothing was removed. Try again. If it keeps failing, move Chargectl to the Trash, and the helper removes everything within a few minutes.' \
  "/Library/PrivilegedHelperTools/Chargectl Service" "/Library/PrivilegedHelperTools/$label" \
  "$app/Contents/MacOS/Chargectl Service"

# Login Items entries can only be removed by the app itself.
for binary in "$app/Contents/MacOS/Chargectl" "$HOME"/.Trash/Chargectl*.app/Contents/MacOS/Chargectl; do
  [[ -x "$binary" ]] && "$binary" --unregister-services 2>/dev/null || true
done

# The helper's root-owned copy; 0.2.0 to 0.2.4 named it after the label.
sudo rm -f "/Library/LaunchDaemons/$label.plist" /private/etc/sudoers.d/chargectl \
  "/Library/PrivilegedHelperTools/Chargectl Service" "/Library/PrivilegedHelperTools/Chargectl Service.new" \
  "/Library/PrivilegedHelperTools/$label" "/Library/PrivilegedHelperTools/$label.new"
sudo rm -rf "/Library/Application Support/Chargectl"
sudo sh -c 'rm -f /Library/Logs/DiagnosticReports/Chargectl* /Library/Logs/DiagnosticReports/Retired/Chargectl* /Library/Logs/DiagnosticReports/chargectld* /Library/Logs/DiagnosticReports/Retired/chargectld*'
rm -rf "$app"

# What Homebrew keeps of the cask, when it installed Chargectl.
brew=
for prefix in /opt/homebrew /usr/local; do
  if [[ -x "$prefix/bin/brew" && ( -d "$prefix/Caskroom/chargectl" || -d "$prefix/Library/Taps/tyldra/homebrew-tools" || -d "$prefix/Library/Taps/tyldra-org/homebrew-tools" ) ]]; then
    brew="$prefix/bin/brew"
  fi
done

# The same cleanup Uninstall runs, read out of Shared/UninstallCleanup.swift so the two cannot
# drift: the Library items, crash reports and /private/var/folders entries, copies in the Trash,
# the Dock tile and Homebrew's record.
section() {
  awk -v name="$1" '$0 ~ "static let " name " = \"\"\"" { take = 1; next } take && /^        """/ { exit } take { sub(/^        /, ""); print }' \
    "$(dirname "$0")/../Shared/UninstallCleanup.swift" |
    sed -e 's/\\(bundleIdentifier)/com.tyldra.chargectl/g' -e 's/\\(widgetsIdentifier)/com.tyldra.chargectl.widgets/g' \
      -e 's/\\(widgetsProcess)/ChargectlWidgets/g' -e 's|\\(tap)|tyldra/tools|g' -e 's|\\(oldTap)|tyldra-org/tools|g'
}
cleanup="$(section files)
$(section trash)
$(section dock)
$(section homebrew)"
if [[ "$cleanup" != *'Containers/$widgets'* ]]; then
  echo 'uninstall.sh: could not read the cleanup from Shared/UninstallCleanup.swift' >&2
  exit 1
fi
sh -c "$cleanup" chargectl-cleanup "$brew" >/dev/null 2>&1 || true

# The root service's cache and temporary folders under /private/var/folders.
sudo sh -c 'for dir in "$(getconf DARWIN_USER_CACHE_DIR)" "$(getconf DARWIN_USER_TEMP_DIR)"; do rm -rf "$dir"'"$id"'*; done'
rm -rf "${TMPDIR:-/tmp}/Chargectl-DerivedData"

user_dirs() { echo "$(getconf DARWIN_USER_CACHE_DIR)" "$(getconf DARWIN_USER_TEMP_DIR)"; }
leftovers=$( { find "$HOME/Library" /Library -maxdepth 3 -name "*$id*" -not -path "*/Caches/Homebrew/*"; for dir in $(user_dirs); do ls -d "$dir"$id*; done; } 2>/dev/null || true)
if [[ -n "$leftovers" ]]; then
  echo "Still present:"; echo "$leftovers"
else
  echo 'Chargectl removed. Nothing left behind.'
fi
