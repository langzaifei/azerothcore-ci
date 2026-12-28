#!/usr/bin/env bash
# Run from the workspace after the core patches have been applied.
set -euo pipefail
export GIT_TERMINAL_PROMPT=0 LC_ALL=C
cut -d' ' -f1,2 modules.lock | diff -u ci/playbot-modules.txt -
while read -r repo branch sha; do
  [[ $sha =~ ^[0-9a-f]{40}$ ]]
  name=${repo##*/}
  module=src/modules/$name
  echo "Checking out $repo $branch $sha" >&2
  mkdir "$module"
  git -C "$module" init -q
  git -C "$module" remote add origin "https://github.com/$repo.git"
  git -C "$module" fetch --no-tags --depth=1 origin "$sha"
  git -C "$module" checkout -q --detach "$sha"
  test "$(git -C "$module" rev-parse HEAD)" = "$sha"
  patches=()
  if [[ $name == mod-playerbots && $PATCH_SET == all ]]; then
    patches+=(ci/patches/module/*.patch)
  fi
  if [[ -f ci/patches_flower/modules/$name.patch ]]; then
    patches+=("ci/patches_flower/modules/$name.patch")
  fi
  # ALE moved to the Unit* API before the Playerbot core did.
  if [[ $name == mod-ale ]] &&
     grep -Fq 'void SetSummonPoint(uint32 mapid,' src/src/server/game/Entities/Player/Player.h &&
     grep -Fq 'player->SetSummonPoint(summoner);' "$module/src/LuaEngine/methods/PlayerMethods.h"; then
    patches+=(ci/patches_flower/compat/mod-ale-summon.patch)
  fi
  for patch in "${patches[@]}"; do
    echo "Applying $patch to $name" >&2
    git -C "$module" apply --index --whitespace=nowarn "$PWD/$patch"
    (cd ci && sha256sum "${patch#ci/}") >> patches.sha256
  done
done < modules.lock

# Local module, no remote revision. Its CMake hook needs the patched bots tree.
patch=patches_flower/standalone/mod-zulaman-reborn.patch
module=src/modules/mod-zulaman-reborn
mkdir "$module"
git -C src apply --no-index --directory="${module#src/}" --whitespace=nowarn "$PWD/ci/$patch"
test -s "$module/mod-zulaman-reborn.cmake"
(cd ci && sha256sum "$patch") >> patches.sha256
