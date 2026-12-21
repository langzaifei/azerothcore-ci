#!/usr/bin/env bash
# Run from the Actions workspace, with ci/, src/ and the staged install.
set -euo pipefail
out=${1:?missing staged installation}
package=azerothcore-linux-x86_64.tar.gz
for server in authserver worldserver; do
  test -x "$out/bin/$server"
  test -s "$out/etc/$server.conf.dist"
  ldd "$out/bin/$server" > "$out/$server.ldd.txt"
  if grep -F 'not found' "$out/$server.ldd.txt"; then exit 1; fi
  sed -i 's|^SourceDirectory = ""$|SourceDirectory = "/opt/azerothcore/sql-source"|' "$out/etc/$server.conf.dist"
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
test -d "$out/bin/lua_scripts/extensions"
test -d "$out/sql-source/modules/mod-playerbots/data/sql/playerbots/base"
mkdir -p "$out/sql-source/modules/mod-playerbots/data/sql/playerbots/archive"
(
  cd ci
  sha256sum -c ../patches.sha256
)
{
  echo "built_at=$(date -u +%FT%TZ)"
  echo "core=langzaifei/azerothcore-wotlk@$(git -C src rev-parse HEAD)"
  echo "ci=langzaifei/azerothcore-ci@$(git -C ci rev-parse HEAD)"
  echo "patch_set=${PATCH_SET:?}"
  echo 'modules=static'
  sed 's/^/module=/' modules.lock
  echo "platform=$(uname -sm)"
  clang++-18 --version
  cat patches.sha256
} > "$out/BUILD-MANIFEST.txt"
cp "$out/BUILD-MANIFEST.txt" dist/
tar -C "$out" -czf "dist/$package" .
cd dist
tar -tzf "$package" > "$package.list"
for file in bin/authserver bin/worldserver etc/authserver.conf.dist etc/worldserver.conf.dist BUILD-MANIFEST.txt; do
  grep -Fxq "./$file" "$package.list"
done
sha256sum "$package" > "$package.sha256"
sha256sum -c "$package.sha256"
