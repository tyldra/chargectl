#!/usr/bin/env bash
# Tests what install.sh does to an installed copy when it is stopped or fails halfway. Run by the
# shell stage of scripts/check.sh.
#
# It runs the script scripts/install-script.sh prints against a folder standing in for
# /Applications, with stand-ins for the macOS tools, so it touches no installed app and also runs
# on Linux. scripts/e2e-test.sh runs the real thing on a release runner.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
apps="$work/Applications"
app="$apps/Chargectl.app"
bin="$work/bin"
passed=0
failed=0

mkdir "$bin"
# stub <name>: a stand-in for a command, from stdin.
stub() {
  { echo '#!/bin/sh'; cat; } >"$bin/$1"
  chmod +x "$bin/$1"
}
stub uname <<<'echo Darwin'
stub sysctl <<<'echo 1'
stub sw_vers <<<'echo 27.0'
stub id <<<'echo 501'
stub pgrep <<<'exit 1'
stub codesign <<<'exit 0'
# curl -fsSL --retry 3 -o <file> <url>
stub curl <<<'printf "the zip" >"$5"'
# ditto -x -k <zip> <folder>
stub ditto <<'STUB'
mkdir -p "$4/Chargectl.app/Contents"
printf 'CFBundleIdentifier=com.tyldra.chargectl\nCFBundleShortVersionString=2.0.0\n' >"$4/Chargectl.app/Contents/Info.plist"
STUB
# PlistBuddy -c "Print :<key>" <file>
stub PlistBuddy <<<'sed -n "s/^${2#Print :}=//p" "$3"'
# mv, but the first move to the app's place does what WHEN says: a signal for the script, or fail.
stub mv <<'STUB'
if [ "$2" = "$APP" ] && [ -n "$WHEN" ] && [ ! -e "$MARK" ]; then
  : >"$MARK"
  [ "$WHEN" = fail ] || kill -s "$WHEN" "$PPID"
  exit 1
fi
exec /bin/mv "$@"
STUB

sha256=$(printf 'the zip' | shasum -a 256 | cut -d ' ' -f 1)
RELEASE_CERTIFICATE_SHA1=$(printf 'A%.0s' {1..40}) \
  "$root/scripts/install-script.sh" 2.0.0 "$sha256" https://example.invalid |
  sed -e "s|/Applications|$apps|g" -e "s|/usr/libexec/PlistBuddy|$bin/PlistBuddy|g" \
    -e "s|/opt/homebrew /usr/local|$work/no-homebrew|" >"$work/install.sh"

# expect <shell> <signal, fail or nothing> <installed version or none> <version expected after> [gone]
# gone: nothing reads the script's messages after the first, as when Terminal was closed.
expect() {
  local shell=$1 when=$2 before=$3 after=$4 reader=${5:-} rc=0 now=none left
  rm -rf "$apps" "$work/mark"
  mkdir "$apps"
  if [[ "$before" != none ]]; then
    mkdir -p "$app/Contents"
    printf 'CFBundleIdentifier=com.tyldra.chargectl\nCFBundleShortVersionString=%s\n' "$before" >"$app/Contents/Info.plist"
  fi
  local run=(env "PATH=$bin:$PATH" "APP=$app" "WHEN=$when" "MARK=$work/mark" CHARGECTL_NO_OPEN=1 "$shell" "$work/install.sh")
  if [[ "$reader" == gone ]]; then
    "${run[@]}" 2>&1 | head -n 1 >"$work/log" || rc=$?
  else
    "${run[@]}" >"$work/log" 2>&1 || rc=$?
  fi
  if [[ -e "$app" ]]; then now=$(sed -n 's/^CFBundleShortVersionString=//p' "$app/Contents/Info.plist"); fi
  left=$(find "$apps" -mindepth 1 -maxdepth 1 ! -name Chargectl.app)
  # A run that was stopped or failed must say so in its exit status.
  if [[ "$now" == "$after" && -z "$left" && ( -z "$when" && $rc -eq 0 || -n "$when" && $rc -ne 0 ) ]]; then
    passed=$((passed + 1))
  else
    printf 'FAIL: %s, %s over %s%s\n  expected %s, found %s, exit status %s, left behind: %s\n' \
      "$shell" "${when:-no fault}" "$before" "${reader:+, messages unread}" "$after" "$now" "$rc" "${left:-nothing}" >&2
    sed 's/^/  /' "$work/log" >&2
    failed=$((failed + 1))
  fi
}

for shell in sh dash; do
  command -v "$shell" >/dev/null || continue
  for reader in '' gone; do
    expect "$shell" '' none 2.0.0 "$reader"
    expect "$shell" '' 1.0.0 2.0.0 "$reader"
    for when in HUP INT TERM fail; do
      expect "$shell" "$when" 1.0.0 1.0.0 "$reader"
      expect "$shell" "$when" none none "$reader"
    done
  done
done

echo "install-script.test.sh: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
