#!/usr/bin/env bash
# Measures this checkout's CPU use beside the last release's, one after the other on the same
# Mac, and prints both tables as Markdown. The release workflow runs it on a GitHub Mac and puts
# the result in the run's summary, so a dashboard that got heavier shows before it ships.
#
#   ./scripts/compare-cpu.sh [tag]    the release to compare with; default: the newest v* tag
#                                     other than this version
#
# Like measure-cpu.sh, it runs Debug builds with sample data and never touches the helper.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"
root=$CHARGECTL_ROOT
version=$("$root/scripts/version.sh")
previous=${1:-$(git -C "$root" tag --list 'v*' --sort=-v:refname | grep -vx "v$version" | head -1 || true)}
work=$(mktemp -d)
cleanup() {
  git -C "$root" worktree remove --force "$work/previous" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

# measure <title> <Chargectl.app>: one table, in a code block.
measure() {
  echo "### $1"
  echo
  echo '```text'
  "$root/scripts/measure-cpu.sh" "$2"
  echo '```'
  echo
}

CHARGECTL_DERIVED_DATA="$work/now" "$root/scripts/build.sh" Debug >&2
echo "## CPU use: $version beside ${previous:-no earlier release}"
echo
echo "Measured one after the other on the same runner, with sample data. A runner is a virtual Mac, so compare the tables with each other, not with numbers from a real Mac. A page that uses clearly more than before needs a reason before it ships."
echo
measure "This version, $version" "$work/now/Build/Products/Debug/Chargectl.app"
if [[ -n "$previous" ]]; then
  git -C "$root" worktree add -q --detach "$work/previous" "$previous"
  if CHARGECTL_DERIVED_DATA="$work/before" "$work/previous/scripts/build.sh" Debug >&2; then
    measure "$previous" "$work/before/Build/Products/Debug/Chargectl.app"
  else
    echo "$previous didn't build on this runner, so there's nothing to compare with."
  fi
fi
