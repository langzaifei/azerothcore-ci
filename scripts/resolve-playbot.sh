#!/usr/bin/env bash
# Resolve each branch once. A change to any module must invalidate a scheduled build.
set -euo pipefail
export GIT_TERMINAL_PROMPT=0
resolve() {
  local sha
  sha=$(git ls-remote --exit-code "https://github.com/$1.git" "refs/heads/$2" | cut -f1)
  [[ $sha =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid revision for $1 $2" >&2; exit 1; }
  printf '%s' "$sha"
}
core=$(resolve "$CORE_REPO" Playerbot)
while read -r repo branch; do
  [[ $repo =~ ^[A-Za-z0-9-]+/mod-[a-z0-9-]+$ && $branch =~ ^[a-zA-Z0-9._/-]+$ ]]
  sha=$(resolve "$repo" "$branch")
  printf '%s %s %s\n' "$repo" "$branch" "$sha"
done < ci/playbot-modules.txt > modules.lock
test -s modules.lock
key=$({ printf '%s\n' "$GITHUB_SHA" "$core" "$PATCH_SET"; cat modules.lock; } | sha256sum | cut -c1-24)
build=true
if [[ $GITHUB_EVENT_NAME == schedule ]]; then
  # A failed publish must be retried even when the temporary artifact exists.
  last=$(gh api "repos/$GITHUB_REPOSITORY/releases?per_page=100" --jq '
    [.[] | select(.draft == false and .prerelease == false) |
      select(([.assets[]? | select(.state == "uploaded" and .size > 0) | .name] |
        contains(["azerothcore-linux-x86_64.tar.gz", "azerothcore-linux-x86_64.tar.gz.sha256", "BUILD-MANIFEST.txt"])))] |
    .[0].tag_name')
  if [[ $last == *-"$key" ]]; then build=false; fi
fi
{
  printf 'core=%s\nkey=%s\nbuild=%s\n' "$core" "$key" "$build"
  echo 'modules<<END_MODULES'
  cat modules.lock
  echo 'END_MODULES'
} >> "$GITHUB_OUTPUT"
{
  printf 'Core `%s` · CI `%s` · patches `%s` · build `%s`\n\n' "$core" "$GITHUB_SHA" "$PATCH_SET" "$build"
  printf '```\n'
  cat modules.lock
  printf '```\n'
} >> "$GITHUB_STEP_SUMMARY"
