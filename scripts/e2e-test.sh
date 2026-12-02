#!/usr/bin/env bash
# End-to-end test of a packaged Chargectl release, run by the release workflow on
# the runner that built it, before anything is attested or published.
#
#   ./scripts/e2e-test.sh <Chargectl-<version>.zip>
#
# Unpacked part, safe on any Mac: unpacks the zip as Homebrew and Archive Utility
# do, then checks the app, its helper and its widgets: signed and sealed, built
# for Apple silicon, carrying the version in project.yml and naming the
# certificate they are signed with, which the helper and the updater check.
#
# Installed part, only on GitHub's own runners with CHARGECTL_E2E_INSTALL=1:
# installs the zip through the cask scripts/cask.sh prints, opens the app,
# then uninstalls it with --zap and checks nothing is left. Never run it on
# your Mac: it replaces /Applications/Chargectl.app, and the zap deletes
# Chargectl's settings, history and helper.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ $# -ne 1 || ! -f "$1" ]]; then
  echo 'Usage: e2e-test.sh <Chargectl-<version>.zip>' >&2
  exit 2
fi
zip="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
version=$("$root/scripts/version.sh")
work=$(mktemp -d)
taps=''
passed=0
failed=0
skipped=()

cleanup() {
  rm -rf "$work"
  if [[ -n "$taps" ]]; then rm -rf "$taps/chargectl-e2e"; fi
}
trap cleanup EXIT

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

if [[ "${CI:-}" == true && "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted &&
  "${CHARGECTL_E2E_INSTALL:-}" == 1 ]]; then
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

  check 'brew uninstalls the cask with --zap' brew uninstall --cask --zap chargectl-e2e/cask/chargectl
  stopped=false
  for _ in $(seq 10); do
    if ! pgrep -xq Chargectl; then stopped=true; break; fi
    sleep 1
  done
  if [[ $stopped == true ]]; then pass 'the uninstall stopped the app'; else fail 'the uninstall stopped the app'; fi
  check 'the app is gone from /Applications' test ! -e "$installed"
  # Every path the cask's zap names, globs included.
  left=()
  while IFS= read -r path; do
    # compgen -G expands the cask's globs without splitting paths at spaces, and
    # prints only paths that exist.
    while IFS= read -r match; do
      left+=("$match")
    done < <(compgen -G "${path/#\~/$HOME}" || true)
  done < <(sed -n '/^  zap trash: \[/,/^  \]/s/^ *"\(.*\)",$/\1/p' "$cask")
  if [[ ${#left[@]} -eq 0 ]]; then pass 'the zap left none of its paths'; else
    fail "the zap left $(printf '"%s" ' "${left[@]}")"
  fi
else
  skip 'install, launch and uninstall through the cask (GitHub Actions with CHARGECTL_E2E_INSTALL=1 only)'
fi
skip "the helper (installing it needs an administrator's approval, and a runner has no battery)"

printf '\n%d passed, %d failed, %d skipped\n' "$passed" "$failed" "${#skipped[@]}"
for item in "${skipped[@]}"; do printf '  skipped: %s\n' "$item"; done
[[ $failed -eq 0 ]]
