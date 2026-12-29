#!/bin/bash
# Download a native Apple Silicon release into a new directory.
set -euo pipefail
repo=langzaifei/azerothcore-ci
prefix=${1:?usage: install-artifact.sh NEW_DIRECTORY [macos-RUN-ATTEMPT]}
tag=${2:-}
if [[ -e $prefix || -L $prefix ]]; then
  echo "Choose a new installation directory: $prefix already exists" >&2
  exit 1
fi
if [[ -z $tag ]]; then
  tag=$(gh release list --repo "$repo" --exclude-drafts --exclude-pre-releases --limit 100 \
    --json tagName --jq '[.[] | .tagName | select(startswith("macos-"))][0] // empty')
fi
[[ $tag =~ ^macos-[0-9]+-[0-9]+$ ]] || { echo 'No matching macOS release' >&2; exit 1; }
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
package=azerothcore-macos-arm64.tar.gz
gh release download "$tag" --repo "$repo" --dir "$stage" \
  --pattern "$package" --pattern "$package.sha256" --pattern BUILD-MANIFEST-macos.txt
(
  cd "$stage"
  shasum -a 256 "$package" | diff -u "$package.sha256" -
  mkdir server
  tar -xzf "$package" -C server
  cmp BUILD-MANIFEST-macos.txt server/BUILD-MANIFEST.txt
  grep -Fxq 'platform=Darwin arm64' server/BUILD-MANIFEST.txt
  for exe in server/bin/authserver server/bin/worldserver; do
    lipo "$exe" -verify_arch arm64
    codesign --verify "$exe"
    "$exe" --version
  done
)
mkdir "$prefix"
cp -R "$stage/server/." "$prefix/"
echo "Installed $tag in $prefix"
