#!/usr/bin/env bash
# Tests when uninstall.sh stops because wall power may still be cut, which copy of the helper it
# runs as root, and that it goes on when the helper cannot run. Run by the shell stage of
# scripts/check.sh.
#
# It runs a copy of the script whose folders all lie in a temporary one, with stand-ins for sudo,
# launchctl and the helper, so it touches no installed app and also runs on Linux.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mac="$work/mac"
bin="$work/bin"
log="$work/calls"
label=com.tyldra.chargectl.daemon
installed="$mac/Library/PrivilegedHelperTools/Chargectl Service"
legacy="$mac/Library/PrivilegedHelperTools/$label"
bundled="$mac/Applications/Chargectl.app/Contents/MacOS/Chargectl Service"
plist="$mac/Library/LaunchDaemons/$label.plist"
passed=0
failed=0

mkdir -p "$bin" "$work/scripts" "$work/Shared"
# stub <name>: a stand-in for a command, from stdin.
stub() {
  { echo '#!/bin/sh'; cat; } >"$bin/$1"
  chmod +x "$bin/$1"
}
# sudo -v, or sudo <command...>; like sudo, it ends with 1 when it cannot start the command.
stub sudo <<'STUB'
[ "$1" = -v ] && exit 0
"$@"
rc=$?
case $rc in 126 | 127) exit 1 ;; esac
exit "$rc"
STUB
# launchd takes the job back on the second try, as just after bootout.
stub launchctl <<'STUB'
echo "launchctl $1" >>"$LOG"
[ "$1" != bootstrap ] || [ "$(grep -c bootstrap "$LOG")" -ge 2 ]
STUB
stub pkill <<<'exit 0'
stub sleep <<<'exit 0'
stub getconf <<<'echo "$MAC/var/"'

# The user's cleanup is UninstallCleanupTests' business; here it does nothing.
for section in files trash dock homebrew; do
  printf '    static let %s = """\n        : %s\n        """\n' "$section" "'Containers/\$widgets'"
done >"$work/Shared/UninstallCleanup.swift"
sed -E -e "s#(^|[= \"'])/(Applications|Library|private|opt/homebrew|usr/local)#\\1$mac/\\2#g" \
  "$root/scripts/uninstall.sh" >"$work/scripts/uninstall.sh"
# Never run a copy that still names a real folder, whatever the script gains later.
left=$(sed -e '/^ *#/d' -e "s#$mac/[^\" ]*##g" -e 's#"$HOME/Library"##g' -e 's#$prefix/[^" ]*##g' "$work/scripts/uninstall.sh" |
  grep -E '/(Applications|Library|System|Users|private|opt|usr|var|etc)' || true)
if [[ -n "$left" ]]; then
  printf 'uninstall.test.sh: the copy of uninstall.sh still names real folders:\n%s\n' "$left" >&2
  exit 1
fi

# helper <path> <name> <exit status, or broken for one that cannot start>
helper() {
  mkdir -p "$(dirname "$1")"
  if [[ "$3" == broken ]]; then
    echo '#!/nonexistent/interpreter' >"$1"
  else
    printf '#!/bin/sh\necho "%s $1" >>"$LOG"\nexit %s\n' "$2" "$3" >"$1"
  fi
  chmod +x "$1"
}

# expect <description> <removed or kept> <calls expected, joined with commas>
# Runs uninstall.sh on the files the case put in place.
expect() {
  local rc=0 now=removed calls wanted=0
  : >"$log"
  env "PATH=$bin:$PATH" "HOME=$mac/home" "TMPDIR=$mac/tmp" "MAC=$mac" "LOG=$log" \
    "$BASH" "$work/scripts/uninstall.sh" >"$work/output" 2>&1 || rc=$?
  if [[ -e "$plist" || -e "$installed" || -e "$legacy" || -e "$mac/Applications/Chargectl.app" ]]; then now=kept; fi
  calls=$(paste -sd , - <"$log")
  if [[ "$2" == kept ]]; then
    wanted=1
    grep -q '^Wall power could not be reconnected, so nothing was removed\.' "$work/output" || now='kept without a message'
    cmp -s "$work/before" <(cd "$mac" && find . | sort) || now='partly removed'
  fi
  if [[ "$now" == "$2" && "$rc" -eq "$wanted" && "$calls" == "$3" ]]; then
    passed=$((passed + 1))
  else
    printf 'FAIL: %s\n  expected %s, %s\n  found %s, %s, exit status %s\n' "$1" "$2" "$3" "$now" "$calls" "$rc" >&2
    sed 's/^/  /' "$work/output" >&2
    failed=$((failed + 1))
  fi
}

# mac_with <installed> <legacy> <bundled>: a Mac with these helpers, each an exit status, broken
# or none. The root-owned ones come with their launchd job.
mac_with() {
  rm -rf "$mac"
  mkdir -p "$mac/home/Library" "$mac/tmp" "$mac/Library/LaunchDaemons" "$mac/Applications/Chargectl.app"
  if [[ "$1" != none ]]; then helper "$installed" installed "$1"; fi
  if [[ "$2" != none ]]; then helper "$legacy" legacy "$2"; fi
  if [[ "$3" != none ]]; then helper "$bundled" bundled "$3"; fi
  if [[ "$1$2" != nonenone ]]; then : >"$plist"; fi
  (cd "$mac" && find . | sort) >"$work/before"
}

again='launchctl enable,launchctl bootstrap,launchctl bootstrap'
mac_with 0 none 0
expect 'root runs its own copy, not the one in the app' removed 'launchctl bootout,installed --restore'
mac_with none 0 0
expect 'the copy 0.2.0 to 0.2.4 installed comes before the one in the app' removed 'launchctl bootout,legacy --restore'
mac_with none none 0
expect 'the copy in the app is used when there is no other' removed 'launchctl bootout,bundled --restore'
mac_with 1 none 0
expect 'wall power still cut: nothing goes and the helper starts again' kept "launchctl bootout,installed --restore,$again"
mac_with none none 1
expect 'wall power still cut, without an installed helper to start' kept 'launchctl bootout,bundled --restore'
mac_with broken none 0
expect 'a helper that cannot start does not block the removal' removed 'launchctl bootout'
mac_with 134 none 0
expect 'a helper that crashes does not block the removal' removed 'launchctl bootout,installed --restore'
mac_with none none none
expect 'no helper left to run' removed 'launchctl bootout'

echo "uninstall.test.sh: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
