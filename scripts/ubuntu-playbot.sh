#!/usr/bin/env bash
# Invoke from an empty workspace containing the CI clone as ci/.
set -euo pipefail
export CORE_REPO=mod-playerbots/azerothcore-wotlk PATCH_SET=${1:-all}
export GITHUB_EVENT_NAME=local GITHUB_REPOSITORY=langzaifei/azerothcore-ci
export GITHUB_OUTPUT="$PWD/resolved.txt" GITHUB_STEP_SUMMARY=/dev/null
case $PATCH_SET in all|server-only) ;; *) exit 2 ;; esac
for path in src build stage dist resolved.txt modules.lock patches.sha256; do
  [[ ! -e $path ]] || { echo "Use a fresh workspace, found $path" >&2; exit 1; }
done
GITHUB_SHA=$(git -C ci rev-parse HEAD)
export GITHUB_SHA
bash ci/scripts/resolve-playbot.sh
core=$(sed -n 's/^core=//p' resolved.txt)
[[ $core =~ ^[0-9a-f]{40}$ ]]
git init -q src
git -C src remote add origin "https://github.com/$CORE_REPO.git"
git -C src fetch --no-tags --depth=1 origin "$core"
git -C src checkout -q --detach "$core"
bash ci/scripts/apply-playbot.sh src "$PATCH_SET" > patches.sha256
bash ci/scripts/checkout-playbot-modules.sh
bash ci/scripts/build-playbot.sh
bash ci/scripts/package-playbot.sh stage/opt/azerothcore
