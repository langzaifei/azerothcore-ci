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
  if [[ $name == mod-playerbots ]]; then
    if [[ $PATCH_SET == all ]]; then
      patches+=(ci/patches/module/*.patch)
    fi
    # Numbered Playerbots diffs are relative to the module checkout, in C locale order.
    test -s ci/patches_flower/0052-playerbots-zulaman-reborn.patch
    patches+=(ci/patches_flower/[0-9][0-9][0-9][0-9]-playerbots-*.patch)
  fi
  if [[ -f ci/patches_flower/modules/$name.patch ]]; then
    patches+=("ci/patches_flower/modules/$name.patch")
  fi
  if [[ $name == mod-ale ]]; then
    player=src/src/server/game/Entities/Player/Player.h
    methods=$module/src/LuaEngine/methods/PlayerMethods.h
    # ALE #416 moved five calls to PlayerMovementMgr ahead of the Playerbot fork.
    if grep -Fq 'player->GetMovementMgr().SetSummonPoint(summoner);' "$methods" &&
       ! grep -Fq 'GetMovementMgr()' "$player"; then
      patches+=(ci/patches_flower/compat/mod-ale-movement.patch)
    fi
    # Older cores also need coordinates after the movement patch above.
    if grep -Fq 'void SetSummonPoint(uint32 mapid,' "$player" &&
       grep -Fq 'SetSummonPoint(summoner);' "$methods"; then
      patches+=(ci/patches_flower/compat/mod-ale-summon.patch)
    fi
    # Playerbots #3235 removed FindAmmo and IsAccountType and changed canDispel.
    if grep -Fq 'botAI->FindAmmo()' "$module/src/LuaEngine/methods/Playerbots/PlayerBotAIMethods.h"; then
      patches+=(ci/patches_flower/compat/mod-ale-playerbots.patch)
    fi
  fi
  # The system Bash 3.2 on macOS treats an empty array as unset with nounset.
  for patch in ${patches[@]+"${patches[@]}"}; do
    echo "Applying $patch to $name" >&2
    if ! git -C "$module" apply --index --whitespace=nowarn "$PWD/$patch"; then
      echo "::error file=${patch#ci/}::Cannot apply $patch to $repo@$sha" >&2
      exit 1
    fi
    (cd ci && sha256sum "${patch#ci/}") >> patches.sha256
  done
done < modules.lock

# Install only the new module files. No nested patches are applied at configure time.
patch=patches_flower/modules/mod-zulaman-reborn.patch
module=src/modules/mod-zulaman-reborn
mkdir "$module"
git -C src apply --no-index --directory="${module#src/}" --whitespace=nowarn "$PWD/ci/$patch"
test -s "$module/mod-zulaman-reborn.cmake"
(cd ci && sha256sum "$patch") >> patches.sha256
