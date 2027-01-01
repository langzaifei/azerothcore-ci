#!/usr/bin/env bash
# Run on a fresh core checkout. Standard output is the checksum manifest.
set -euo pipefail
export LC_ALL=C
ci=$(cd "$(dirname "$0")/.." && pwd)
src=$(cd "${1:?missing core checkout}" && pwd)
mode=${2:-all}
cd "$ci"
case "$mode" in
  all)
    patches=(patches/*.patch)
    ;;
  server-only)
    patches=()
    ;;
  *)
    echo "Unknown patch set: $mode" >&2
    exit 2
    ;;
esac
# Numbered Playerbots patches share this directory, but target the later bot checkout.
for patch in patches_flower/*.patch; do
  case ${patch##*/} in
    [0-9][0-9][0-9][0-9]-playerbots-*.patch) continue ;;
  esac
  patches+=("$patch")
done
for required in 0049-playbot-server 0050-azerothcore-zulaman-reborn 0051-zulaman-reborn-scripts; do
  test -s "patches_flower/$required.patch"
done
[[ -z $(git -C "$src" status --porcelain) ]] || { echo 'A clean core checkout is required' >&2; exit 1; }
for patch in "${patches[@]}"; do
  echo "Applying $patch" >&2
  if ! git -C "$src" apply --index --whitespace=nowarn "$ci/$patch"; then
    echo "::error file=$patch::Cannot apply $patch to core $(git -C "$src" rev-parse HEAD)" >&2
    exit 1
  fi
  if ! git -C "$src" diff --cached --quiet HEAD -- modules; then
    echo "Unexpected change to modules in $patch" >&2
    exit 1
  fi
done
sha256sum "${patches[@]}"
