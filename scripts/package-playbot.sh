#!/usr/bin/env bash
# Run from the Actions workspace, with ci/, src/ and the staged install.
set -euo pipefail
out=${1:?missing staged installation}
package=azerothcore-linux-x86_64.tar.gz
manifest=BUILD-MANIFEST.txt
compiler=clang++-18
if [[ $(uname) == Darwin ]]; then
  package=azerothcore-macos-arm64.tar.gz
  manifest=BUILD-MANIFEST-macos.txt
  compiler=clang++
  bash ci/scripts/bundle-dylibs.sh "$out/bin"
  test -s "$out/bin/lib/ossl-modules/legacy.dylib"
  while IFS= read -r file; do
    [[ $(file -b "$file") == *Mach-O* ]] || continue
    lipo "$file" -verify_arch arm64
    codesign --verify "$file"
    if otool -L "$file" | tail -n +2 | grep -E '^[[:space:]]+/(opt|Users|usr/local)/'; then exit 1; fi
  done < <(find "$out/bin" -type f)
fi
for server in authserver worldserver; do
  test -x "$out/bin/$server"
  test -s "$out/etc/$server.conf.dist"
  "$out/bin/$server" --version
  if [[ $(uname) == Linux ]]; then
    ldd "$out/bin/$server" > "$out/$server.ldd.txt"
    if grep -F 'not found' "$out/$server.ldd.txt"; then exit 1; fi
  fi
  sed -i.bak 's|^SourceDirectory = ""$|SourceDirectory = "/opt/azerothcore/sql-source"|' "$out/etc/$server.conf.dist"
  rm "$out/etc/$server.conf.dist.bak"
  grep -Fxq 'SourceDirectory = "/opt/azerothcore/sql-source"' "$out/etc/$server.conf.dist"
done
mkdir -p "$out/sql-source/data/sql" dist
cp -a src/data/sql/{base,create,updates,archive,custom} "$out/sql-source/data/sql/"
cp src/LICENSE src/AUTHORS "$out/"
while read -r repo branch sha; do
  name=${repo##*/}
  module=src/modules/$name
  test "$(git -C "$module" rev-parse HEAD)" = "$sha"
  echo "Checking $name ($branch)"
  for conf in "$module"/conf/*.conf.dist; do
    test -s "$out/etc/modules/${conf##*/}"
  done
  for dir in data/sql sql; do
    if [[ -d $module/$dir ]]; then
      dest=$out/sql-source/modules/$name/$dir
      mkdir -p "$dest"
      cp -a "$module/$dir/." "$dest/"
    fi
  done
  if [[ -f $module/LICENSE ]]; then
    mkdir -p "$out/licenses/$name"
    cp "$module/LICENSE" "$out/licenses/$name/"
  fi
done < modules.lock

# Local Flower module. Only the standard db-world tree belongs in the updater.
za=src/modules/mod-zulaman-reborn
cmp "$za/conf/zulaman_reborn.conf.dist" "$out/etc/modules/zulaman_reborn.conf.dist"
for marker in 'go_za25_portal' 'at_za25_classic_door' 'ZA25: enabled=' 'ZA10: 10H data or portal missing' 'ZA10 swipe' 'ZA10 hatchery' 'ZA10 kidnapper'; do
  LC_ALL=C grep -aFq "$marker" "$out/bin/worldserver" || { echo "Missing $marker" >&2; exit 1; }
done
if LC_ALL=C grep -aEq 'ZA10 startup reset:|ResetOnStartup|DELETE FROM instance WHERE map=568 AND difficulty=2' "$out/bin/worldserver"; then
  echo 'Obsolete ZulAman startup reset detected' >&2
  exit 1
fi
updates=sql-source/modules/mod-zulaman-reborn/data/sql/db-world
baseline=2026_12_29_00_zulaman_reborn.sql
mkdir -p "$out/$updates"
cp -a "$za/data/sql/db-world/." "$out/$updates/"
test -s "$out/$updates/$baseline"
test -s "$out/$updates/2026_12_31_00_zulaman_kidnapper.sql"
test ! -e "$out/$updates/uninstall.sql"
manual=sql/mod-zulaman-reborn
mkdir -p "$out/$manual"
cp "$za"/sql/{upgrade_10h,uninstall}.sql "$out/$manual/"
cp ci/patches_flower/README.md "$za/tools/client_dbc.py" "$out/$manual/"

test -d "$out/bin/lua_scripts/extensions"
test -d "$out/sql-source/modules/mod-playerbots/data/sql/playerbots/base"
mkdir -p "$out/sql-source/modules/mod-playerbots/data/sql/playerbots/archive"
(
  cd ci
  sha256sum -c ../patches.sha256
)
{
  echo "built_at=$(date -u +%FT%TZ)"
  echo "core=${CORE_REPO:?}@$(git -C src rev-parse HEAD)"
  echo "ci=${GITHUB_REPOSITORY:?}@$(git -C ci rev-parse HEAD)"
  echo "patch_set=${PATCH_SET:?}"
  echo 'modules=static'
  echo 'local_module=mod-zulaman-reborn'
  sed 's/^/module=/' modules.lock
  echo "platform=$(uname -sm)"
  "$compiler" --version
  cat patches.sha256
} > "$out/BUILD-MANIFEST.txt"
cp "$out/BUILD-MANIFEST.txt" "dist/$manifest"
export COPYFILE_DISABLE=1
tar -C "$out" -czf "dist/$package" .
cd dist
tar -tzf "$package" > "$package.list"
for file in bin/authserver bin/worldserver etc/authserver.conf.dist etc/worldserver.conf.dist BUILD-MANIFEST.txt \
  etc/modules/zulaman_reborn.conf.dist "$updates/$baseline" "$manual"/{upgrade_10h,uninstall}.sql \
  "$manual"/{README.md,client_dbc.py}; do
  grep -Fxq "./$file" "$package.list"
done
sha256sum "$package" > "$package.sha256"
sha256sum -c "$package.sha256"
