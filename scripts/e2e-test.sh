#!/usr/bin/env bash
# End-to-end test of a packaged Chargectl release, run by the release workflow on
# the signed zip and its disk image, in a job with no secrets, before anything is attested or
# published.
#
#   ./scripts/e2e-test.sh <Chargectl-<version>.zip> [Chargectl-<version>.dmg]
#
# Unpacked part, safe on any Mac: unpacks the zip as Homebrew and Archive Utility
# do, then checks the app, its helper and its widgets: signed and sealed, built
# for Apple silicon, carrying the version in project.yml and naming the
# certificate they are signed with, which the helper and the updater check. The disk image has to
# hold the same app, a link to Applications and the look of its window.
#
# Installed part, only on a GitHub Actions runner with CHARGECTL_E2E_INSTALL=1:
# installs the zip through the cask scripts/cask.sh prints, opens the app,
# then uninstalls it with --zap and checks nothing is left. Then install.sh
# (scripts/install-script.sh) installs it, refusing a bad checksum, another
# certificate, a running app, a newer copy and a copy Homebrew installed, and
# installs over itself. Then it installs and
# opens it again, runs the cleanup Settings › Uninstall Chargectl starts after the
# app quits, built from Shared and detached as the app starts it, and checks that
# everything the cleanup promises is gone. Never run it on your Mac: it replaces
# /Applications/Chargectl.app, and the zap and the cleanup delete Chargectl's
# settings, history, helper and Dock tile.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ $# -lt 1 || $# -gt 2 || ! -f "$1" || ! -f "${2:-$1}" ]]; then
  echo 'Usage: e2e-test.sh <Chargectl-<version>.zip> [Chargectl-<version>.dmg]' >&2
  exit 2
fi
zip="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
dmg=''
if [[ $# -eq 2 ]]; then dmg="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; fi
version=$("$root/scripts/version.sh")
work=$(mktemp -d)
taps=''
passed=0
failed=0
skipped=()

cleanup() {
  if [[ -d "$work/volume" ]]; then hdiutil detach -quiet -force "$work/volume" 2>/dev/null || true; fi
  rm -rf "$work"
  if [[ -n "$taps" ]]; then rm -rf "$taps/chargectl-e2e"; fi
}
# In bash 3.2, an unset variable under set -u runs the EXIT trap with status 0, so the
# script would report success. It succeeds only once its last line has set finished=yes.
finished=no
finish() {
  rc=$?
  cleanup
  [ "$finished" = yes ] || [ "$rc" -ne 0 ] || rc=1
  exit "$rc"
}
trap finish EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

pass() {
  passed=$((passed + 1))
  printf 'ok    %s\n' "$1"
}
fail() {
  failed=$((failed + 1))
  printf 'FAIL  %s\n' "$1" >&2
}
skip() {
  skipped+=("$1")
  printf 'skip  %s\n' "$1"
}
# check <description> <command...>: one named check; its output shows only when it fails.
check() {
  local name=$1 out
  shift
  if out=$("$@" 2>&1); then pass "$name"; else
    fail "$name"
    if [[ -n "$out" ]]; then printf '%s\n' "$out" | sed 's/^/      /' >&2; fi
  fi
}
# equal <description> <expected> <actual>
equal() {
  if [[ "$2" == "$3" ]]; then pass "$1"; else fail "$1: expected '$2', got '$3'"; fi
}

# plist_value <Info.plist> <key>
plist_value() { /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null || true; }
# helper_value <executable> <key>: a string in the Info.plist linked into a command-line tool,
# which launchctl prints as lines of "key" = "value";
helper_value() {
  launchctl plist __TEXT,__info_plist "$1" 2>/dev/null |
    sed -n "s/^[[:space:]]*\"$2\" = \"\(.*\)\";$/\1/p"
}
# signed_identifier <code>: the identifier codesign sealed the code with.
signed_identifier() { codesign -d --verbose=2 "$1" 2>&1 | sed -n 's/^Identifier=//p'; }
# These read a command's whole output first: with pipefail, grep -q quitting early would fail
# the pipe.
has_runtime() {
  local info
  info=$(codesign -d --verbose=2 "$1" 2>&1)
  grep -Eq '^CodeDirectory .*flags=.*runtime' <<<"$info"
}
# has_entitlement <code> <key>: the code is signed with the key set to true.
has_entitlement() {
  local plist="$work/entitlements.plist"
  codesign -d --entitlements - --xml "$1" >"$plist" 2>/dev/null
  [[ "$(plist_value "$plist" "$2")" == true ]]
}
no_quarantine() {
  local attributes
  attributes=$(xattr -r -l "$1")
  ! grep -q com.apple.quarantine <<<"$attributes"
}
is_arm64() {
  local archs
  archs=$(lipo -archs "$1")
  grep -qw arm64 <<<"$archs"
}
matches_checksum() { (cd "$(dirname "$1")" && shasum -a 256 -c "$(basename "$1").sha256"); }
no_crash_report() { ! compgen -G "$HOME/Library/Logs/DiagnosticReports/Chargectl*" >/dev/null; }
# not <command...>: succeeds when the command fails, so check can name a negative.
not() { ! "$@"; }
# wait_until <seconds> <command...>: polls each second until the command succeeds.
wait_until() {
  local seconds=$1
  shift
  for _ in $(seq "$seconds"); do
    if "$@"; then return 0; fi
    sleep 1
  done
  "$@"
}
dock_lists_app() {
  local dock
  dock=$(defaults export com.apple.dock -)
  grep -q '<string>com.tyldra.chargectl</string>' <<<"$dock"
}

# check_app <Chargectl.app> <where>: the checks on an app bundle, unpacked or installed.
check_app() {
  local app=$1 where=$2 helper widgets cert code part
  helper="$app/Contents/MacOS/Chargectl Service"
  widgets="$app/Contents/PlugIns/ChargectlWidgets.appex"
  check "$where: the app's signature and seal hold" codesign --verify --deep --strict "$app"
  check "$where: the helper's signature holds" codesign --verify --strict "$helper"
  check "$where: the widgets' signature holds" codesign --verify --strict "$widgets"
  equal "$where: the app's version" "$version" "$(plist_value "$app/Contents/Info.plist" CFBundleShortVersionString)"
  equal "$where: the helper's version" "$version" "$(helper_value "$helper" CFBundleShortVersionString)"
  equal "$where: the widgets' version" "$version" "$(plist_value "$widgets/Contents/Info.plist" CFBundleShortVersionString)"
  equal "$where: the app's identifier" com.tyldra.chargectl "$(signed_identifier "$app")"
  equal "$where: the helper's identifier" com.tyldra.chargectl.daemon "$(signed_identifier "$helper")"
  equal "$where: the widgets' identifier" com.tyldra.chargectl.widgets "$(signed_identifier "$widgets")"
  check "$where: the app runs on Apple silicon" is_arm64 "$app/Contents/MacOS/Chargectl"
  check "$where: the widgets are sandboxed" has_entitlement "$widgets" com.apple.security.app-sandbox

  # The helper refuses an app, and the updater an update, signed with another
  # certificate than the one built in, so each part must name the one it has.
  cert=$(plist_value "$app/Contents/Info.plist" ChargectlReleaseCertificate)
  if [[ -z "$cert" ]]; then
    if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
      fail "$where: a release names its certificate (ChargectlReleaseCertificate is empty)"
    else
      skip "$where: certificate checks (an ad hoc build names no certificate)"
    fi
    return
  fi
  equal "$where: the helper names the app's certificate" "$cert" "$(helper_value "$helper" ChargectlReleaseCertificate)"
  equal "$where: the widgets name the app's certificate" "$cert" "$(plist_value "$widgets/Contents/Info.plist" ChargectlReleaseCertificate)"
  for part in app helper 'widget extension'; do
    case $part in
      app) code=$app ;;
      helper) code=$helper ;;
      *) code=$widgets ;;
    esac
    check "$where: the $part is signed with that certificate" \
      codesign --verify --strict -R="certificate leaf = H\"$cert\"" "$code"
    check "$where: the $part has the hardened runtime" has_runtime "$code"
  done
}

echo "Chargectl $version, $zip"
equal 'the zip is named for the version in project.yml' "Chargectl-$version.zip" "$(basename "$zip")"
if [[ -f "$zip.sha256" ]]; then
  check 'the zip matches its checksum file' matches_checksum "$zip"
else
  skip 'checksum file (none beside the zip)'
fi

mkdir "$work/unpacked"
ditto -x -k "$zip" "$work/unpacked"
equal 'the zip holds Chargectl.app and nothing else' Chargectl.app "$(ls "$work/unpacked")"
check_app "$work/unpacked/Chargectl.app" unpacked

if [[ -n "$dmg" ]]; then
  equal 'the disk image is named for the version' "Chargectl-$version.dmg" "$(basename "$dmg")"
  check 'the disk image is whole' hdiutil verify -quiet "$dmg"
  mkdir "$work/volume"
  check 'the disk image opens' hdiutil attach -quiet -nobrowse -readonly -mountpoint "$work/volume" "$dmg"
  equal 'it holds Chargectl.app and Applications' 'Applications Chargectl.app' "$(ls "$work/volume" | paste -sd ' ' -)"
  equal 'Applications leads to /Applications' /Applications "$(readlink "$work/volume/Applications")"
  check 'its window has its background' test -s "$work/volume/.background.tiff"
  check 'its window has its layout' test -s "$work/volume/.DS_Store"
  check "its app is the zip's" diff -r "$work/unpacked/Chargectl.app" "$work/volume/Chargectl.app"
  check_app "$work/volume/Chargectl.app" 'in the disk image'
  check 'the disk image closes' hdiutil detach -quiet "$work/volume"
  rmdir "$work/volume" 2>/dev/null || true
else
  skip 'the disk image (none given)'
fi

if [[ "${CI:-}" == true && "${GITHUB_ACTIONS:-}" == true && "${CHARGECTL_E2E_INSTALL:-}" == 1 ]]; then
  installed=/Applications/Chargectl.app
  if [[ -e "$installed" ]]; then
    echo "e2e-test.sh: $installed already exists; this runner is not a fresh one." >&2
    exit 1
  fi
  export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_ENV_HINTS=1
  # A throwaway tap with the cask the release publishes, downloading this zip.
  # Homebrew loads casks only from trusted taps; the trust store is private.
  export XDG_CONFIG_HOME="$work/config"
  taps="$(brew --repository)/Library/Taps"
  cask="$taps/chargectl-e2e/homebrew-cask/Casks/chargectl.rb"
  mkdir -p "$(dirname "$cask")"
  "$root/scripts/cask.sh" "$version" "$(shasum -a 256 "$zip" | awk '{ print $1 }')" |
    sed "s|^  url .*|  url \"file://$zip\"|" >"$cask"
  brew trust --tap chargectl-e2e/cask >/dev/null

  check 'brew installs the cask' brew install --cask chargectl-e2e/cask/chargectl
  check 'the app is in /Applications' test -d "$installed"
  # Homebrew quarantines what it downloads; the cask lifts it, or Gatekeeper
  # refuses to open an app that is not notarized.
  check 'the cask lifted the quarantine' no_quarantine "$installed"
  check_app "$installed" installed

  # A first launch shows setup and installs nothing by itself.
  open -g "$installed"
  started=false
  for _ in $(seq 30); do
    if pgrep -xq Chargectl; then started=true; break; fi
    sleep 1
  done
  if [[ $started == true ]]; then pass 'the app starts'; else fail 'the app starts'; fi
  sleep 10
  check 'the app is still running 10 seconds later' pgrep -xq Chargectl
  check 'the app left no crash report' no_crash_report

  defaults write com.apple.dock persistent-apps -array-add \
    '<dict><key>tile-data</key><dict><key>bundle-identifier</key><string>com.tyldra.chargectl</string></dict><key>tile-type</key><string>file-tile</string></dict>'
  check 'the Dock lists the app before the zap' dock_lists_app
  check 'brew uninstalls the cask with --zap' brew uninstall --cask --zap chargectl-e2e/cask/chargectl
  stopped=false
  for _ in $(seq 10); do
    if ! pgrep -xq Chargectl; then stopped=true; break; fi
    sleep 1
  done
  if [[ $stopped == true ]]; then pass 'the uninstall stopped the app'; else fail 'the uninstall stopped the app'; fi
  check 'the app is gone from /Applications' test ! -e "$installed"
  check 'the zap removed the Dock tile' not dock_lists_app
  # Every path the cask's zap names, globs included.
  left=()
  while IFS= read -r path; do
    # compgen -G expands the cask's globs without splitting paths at spaces, and
    # prints only paths that exist.
    while IFS= read -r match; do
      left+=("$match")
    done < <(compgen -G "${path/#\~/$HOME}" || true)
  done < <(sed -n '/^      trash:  \[/,/^      \]/s/^ *"\(.*\)",$/\1/p' "$cask")
  if [[ ${#left[@]} -eq 0 ]]; then pass 'the zap left none of its paths'; else
    fail "the zap left $(printf '"%s" ' "${left[@]}")"
  fi

  # install.sh, as the README's curl command runs it, with this zip served from a folder. It
  # refuses a zip that doesn't match its checksum, installs, opens the app, refuses while the app
  # runs, then installs again over its own copy. curl doesn't quarantine what it downloads.
  mkdir "$work/serve"
  ln -s "$zip" "$work/serve/Chargectl-$version.zip"
  zip_sha256=$(shasum -a 256 "$zip" | awk '{ print $1 }')
  "$root/scripts/install-script.sh" "$version" "$zip_sha256" "file://$work/serve" >"$work/install.sh"
  "$root/scripts/install-script.sh" "$version" "$(printf '0%.0s' $(seq 64))" "file://$work/serve" >"$work/install-bad.sh"
  check 'install.sh refuses a zip that does not match its checksum' not sh "$work/install-bad.sh"
  check 'the refusal installed nothing' test ! -e "$installed"
  # The same app signed by someone else, in a zip whose checksum matches: refused too.
  mkdir "$work/other" "$work/serve-other"
  ditto -x -k "$zip" "$work/other"
  codesign --force --deep --sign - "$work/other/Chargectl.app"
  ditto -c -k --keepParent "$work/other/Chargectl.app" "$work/serve-other/Chargectl-$version.zip"
  other_sha256=$(shasum -a 256 "$work/serve-other/Chargectl-$version.zip" | awk '{ print $1 }')
  "$root/scripts/install-script.sh" "$version" "$other_sha256" "file://$work/serve-other" >"$work/install-other.sh"
  check 'install.sh refuses an app signed with another certificate' not sh "$work/install-other.sh"
  check 'that refusal installed nothing' test ! -e "$installed"
  check 'install.sh installs the app' sh "$work/install.sh"
  check 'install.sh put the app in /Applications' test -d "$installed"
  check 'install.sh left no quarantine' no_quarantine "$installed"
  check_app "$installed" 'installed by install.sh'
  if wait_until 30 pgrep -xq Chargectl; then pass 'install.sh opened the app'; else fail 'install.sh opened the app'; fi
  check 'install.sh refuses while the app runs' not sh "$work/install.sh"
  pkill -x Chargectl || true
  if wait_until 10 not pgrep -xq Chargectl; then pass 'the app quits'; else fail 'the app quits'; fi
  check 'install.sh installs again over its own copy' env CHARGECTL_NO_OPEN=1 sh "$work/install.sh"
  check 'install.sh left the app closed with CHARGECTL_NO_OPEN=1' not pgrep -xq Chargectl
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 999.0.0' "$installed/Contents/Info.plist"
  check 'install.sh refuses to replace a newer copy' not env CHARGECTL_NO_OPEN=1 sh "$work/install.sh"
  equal 'the newer copy stays' 999.0.0 "$(plist_value "$installed/Contents/Info.plist" CFBundleShortVersionString)"
  check 'the app is still in /Applications' test -d "$installed"
  rm -rf "$installed"

  # The disk image as people use it: opened in Finder, photographed in both appearances, and the
  # app copied out of it. CHARGECTL_E2E_PICTURES is where the pictures go.
  if [[ -n "$dmg" ]]; then
    for appearance in light dark; do
      if [[ $appearance == dark ]]; then defaults write -g AppleInterfaceStyle Dark; fi
      killall Finder || true
      sleep 3
      check "Finder opens the disk image ($appearance)" open "$dmg"
      sleep 6
      if [[ -n "${CHARGECTL_E2E_PICTURES:-}" ]]; then
        mkdir -p "$CHARGECTL_E2E_PICTURES"
        screencapture -x "$CHARGECTL_E2E_PICTURES/disk-image-$appearance.png" || true
      fi
      if [[ $appearance == dark ]]; then ditto /Volumes/Chargectl/Chargectl.app "$installed"; fi
      check "the disk image ejects ($appearance)" hdiutil detach -quiet -force /Volumes/Chargectl
    done
    defaults delete -g AppleInterfaceStyle || true
    check_app "$installed" 'dragged from the disk image'
    open -g "$installed"
    if wait_until 30 pgrep -xq Chargectl; then pass 'the dragged app starts'; else fail 'the dragged app starts'; fi
    pkill -x Chargectl || true
    if wait_until 10 not pgrep -xq Chargectl; then pass 'the dragged app quits'; else fail 'the dragged app quits'; fi
    rm -rf "$installed"
  fi

  # Settings › Uninstall Chargectl: the app deletes itself and its data, starts
  # UninstallCleanup.script in a session of its own and quits. The script waits for it to quit,
  # then removes what quitting wrote again, copies in the Trash, the Dock tile and Homebrew's
  # record. The button needs the GUI, so a small program built from the same Shared files starts
  # the script as AppModel.cleanUpAfterQuitting does and exits. What is left of its session is
  # then ended, as launchd ends what a quitting app leaves, which killed the script in #140.
  check 'brew installs the cask again for Uninstall' brew install --cask chargectl-e2e/cask/chargectl
  check 'install.sh refuses a copy Homebrew installed' not env CHARGECTL_NO_OPEN=1 sh "$work/install.sh"
  open -g "$installed"
  if wait_until 30 pgrep -xq Chargectl; then pass 'the app starts again'; else fail 'the app starts again'; fi
  sleep 5
  pkill -x Chargectl || true
  if wait_until 10 not pgrep -xq Chargectl; then pass 'the app quits'; else fail 'the app quits'; fi
  # Uninstall deletes the installed app before it starts the cleanup.
  rm -rf "$installed"

  mkdir "$work/uninstall"
  cat >"$work/uninstall/main.swift" <<'SWIFT'
import Darwin

let argument = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ""
// Ends every process left in the session that the process ID in the next argument leads, as
// launchd ends what a quitting app leaves behind.
if argument == "--end-session" {
    let session = pid_t(CommandLine.arguments[2]) ?? 0
    var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 64)
    let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    for pid in pids.prefix(Int(max(count, 0))) where session > 0 && pid > 0 && getsid(pid) == session {
        kill(pid, SIGTERM)
    }
    exit(0)
}
if argument == "--paths" {
    for item in UninstallCleanup.libraryItems { print(item) }
    for prefix in UninstallCleanup.crashReportPrefixes { print("Logs/DiagnosticReports/\(prefix)-e2e.ips") }
    exit(0)
}
// A launched app leads a session of its own; so does this stand-in for it. The arguments are
// those AppModel.cleanUpAfterQuitting passes: brew, then the process the script waits for.
setsid()
let started = DetachedProcess.run([
    "/bin/sh", "-c", UninstallCleanup.script, "chargectl-cleanup", argument, String(getpid()),
])
exit(started == nil ? 1 : 0)
SWIFT
  launcher="$work/uninstall/cleanup"
  check 'the cleanup builds from Shared' xcrun swiftc -swift-version 5 -o "$launcher" \
    "$root/Shared/UninstallCleanup.swift" "$root/Shared/DetachedProcess.swift" "$work/uninstall/main.swift"

  # What the cleanup promises to remove, created where the app's run did not, so each check
  # below sees something to remove.
  id=com.tyldra.chargectl
  library_items=()
  while IFS= read -r item; do library_items+=("$item"); done < <("$launcher" --paths)
  defaults write "$id" ChargectlE2E -bool true
  for item in ${library_items[@]+"${library_items[@]}"}; do
    path="$HOME/Library/$item"
    if [[ ! -e "$path" && "$item" != Preferences/* ]]; then
      mkdir -p "$(dirname "$path")" 2>/dev/null && touch "$path" 2>/dev/null || true
    fi
  done
  darwin_dirs=("$(getconf DARWIN_USER_CACHE_DIR)" "$(getconf DARWIN_USER_TEMP_DIR)")
  for dir in "${darwin_dirs[@]}"; do mkdir -p "$dir$id"; done
  trashed="$HOME/.Trash/Chargectl 2.app"
  ditto "$work/unpacked/Chargectl.app" "$trashed" 2>/dev/null || true
  defaults write com.apple.dock persistent-apps -array-add \
    "<dict><key>tile-data</key><dict><key>bundle-identifier</key><string>$id</string></dict><key>tile-type</key><string>file-tile</string></dict>"
  seeded=()
  for item in ${library_items[@]+"${library_items[@]}"}; do
    if [[ -e "$HOME/Library/$item" ]]; then seeded+=("$HOME/Library/$item"); else
      skip "Uninstall removes ~/Library/$item (it did not exist before Uninstall)"
    fi
  done
  if [[ -e "$trashed" ]]; then seeded+=("$trashed"); else skip 'Uninstall removes copies in the Trash (~/.Trash is not writable here)'; fi
  check 'the Dock lists the app before Uninstall' dock_lists_app
  check 'Homebrew records the cask before Uninstall' test -d "$(brew --prefix)/Caskroom/chargectl"

  "$launcher" "$(brew --prefix)/bin/brew" &
  launcher_pid=$!
  if wait "$launcher_pid"; then pass 'the cleanup starts'; else fail 'the cleanup starts'; fi
  "$launcher" --end-session "$launcher_pid" || true
  check 'the cleanup outlives the session that started it' pgrep -fq chargectl-cleanup
  if wait_until 120 not pgrep -fq chargectl-cleanup; then pass 'the cleanup finishes'; else
    fail 'the cleanup finishes within 2 minutes'
  fi

  left=()
  for path in ${seeded[@]+"${seeded[@]}"}; do
    if [[ -e "$path" ]]; then left+=("$path"); fi
  done
  for dir in "${darwin_dirs[@]}"; do
    while IFS= read -r match; do left+=("$match"); done < <(compgen -G "$dir$id*" || true)
  done
  if [[ ${#left[@]} -eq 0 ]]; then pass 'Uninstall left none of its files'; else
    fail "Uninstall left $(printf '"%s" ' "${left[@]}")"
  fi
  check 'Uninstall removed the preferences from cfprefsd' not defaults read "$id" ChargectlE2E
  check 'the app is gone after Uninstall' test ! -e "$installed"
  check 'Uninstall removed the Dock tile' not dock_lists_app
  check "Uninstall removed Homebrew's record" test ! -e "$(brew --prefix)/Caskroom/chargectl"
  check 'the widget extension is not running' not pgrep -xq ChargectlWidgets
  skip "Uninstall's helper and Login Items steps (they run inside the app, and no helper is installed on a runner)"
else
  skip 'install, launch and uninstall through the cask and install.sh (GitHub Actions with CHARGECTL_E2E_INSTALL=1 only)'
  skip "Uninstall's cleanup after the app quits (GitHub Actions with CHARGECTL_E2E_INSTALL=1 only)"
fi
skip "the helper (installing it needs an administrator's approval, and a runner has no battery)"

printf '\n%d passed, %d failed, %d skipped\n' "$passed" "$failed" "${#skipped[@]}"
for item in "${skipped[@]}"; do printf '  skipped: %s\n' "$item"; done
if [[ $failed -ne 0 ]]; then exit 1; fi
finished=yes
