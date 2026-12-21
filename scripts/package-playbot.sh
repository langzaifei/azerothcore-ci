#!/usr/bin/env bash
# Run from the Actions workspace, with ci/, src/ and the staged install.
set -euo pipefail
out=${1:?missing staged installation}
package=${2:?missing package name}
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
(
  cd ci
  sha256sum -c ../patches.sha256
)
{
  echo "built_at=$(date -u +%FT%TZ)"
  echo "core=langzaifei/azerothcore-wotlk@$(git -C src rev-parse HEAD)"
  echo "ci=langzaifei/azerothcore-ci@$(git -C ci rev-parse HEAD)"
  echo "patch_set=${PATCH_SET:?}"
  echo 'modules=none'
  echo "platform=$(uname -sm)"
  clang++-18 --version
  cat patches.sha256
} > "$out/BUILD-MANIFEST.txt"
tar -C "$out" -czf "dist/$package.tar.gz" .
cd dist
tar -tzf "$package.tar.gz" > "$package.list"
for file in bin/authserver bin/worldserver etc/authserver.conf.dist etc/worldserver.conf.dist BUILD-MANIFEST.txt; do
  grep -Fxq "./$file" "$package.list"
done
sha256sum "$package.tar.gz" > "$package.tar.gz.sha256"
sha256sum -c "$package.tar.gz.sha256"
