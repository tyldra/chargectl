#!/usr/bin/env bash
# Makes the disk image people drag Chargectl out of, from a packaged zip.
#
#   ./scripts/disk-image.sh <Chargectl-<version>.zip>
#
# Writes Chargectl-<version>.dmg beside the zip and prints its path. The app inside is the zip's,
# signature and all; nothing is signed here. packaging/dmg holds how its window looks.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ $# -ne 1 || ! -f "$1" || "$1" != *.zip ]]; then
  echo 'Usage: disk-image.sh <Chargectl-<version>.zip>' >&2
  exit 2
fi
zip=$1
dmg="${zip%.zip}.dmg"
work=$(mktemp -d)
# In bash 3.2, an unset variable under set -u runs the EXIT trap with status 0, so the
# script would report success. It succeeds only once its last line has set finished=yes.
finished=no
finish() {
  rc=$?
  rm -rf "$work"
  [ "$finished" = yes ] || [ "$rc" -ne 0 ] || rc=1
  exit "$rc"
}
trap finish EXIT

ditto -x -k "$zip" "$work/app"
codesign --verify --deep --strict "$work/app/Chargectl.app"
python3 -m venv "$work/python"
"$work/python/bin/pip" install --quiet --disable-pip-version-check --require-hashes --only-binary :all: \
  --requirement "$root/packaging/dmg/requirements.txt" >&2
# The system's own scan of a new volume sometimes keeps it busy.
for attempt in 1 2 3; do
  rm -f "$dmg"
  if "$work/python/bin/dmgbuild" --settings "$root/packaging/dmg/settings.py" -D app="$work/app/Chargectl.app" \
    -D background="$root/packaging/dmg/background.tiff" Chargectl "$dmg" >&2; then
    break
  fi
  [ "$attempt" -lt 3 ] || exit 1
  sleep 5
done
hdiutil verify -quiet "$dmg"
echo "$dmg"
finished=yes
