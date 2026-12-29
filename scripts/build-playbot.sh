#!/usr/bin/env bash
# Run from the workspace containing ci/ and src/ on Ubuntu or macOS.
set -euo pipefail
if [[ $(uname) == Darwin ]]; then
  test "$(uname -m)" = arm64
  mysql=${MYSQL_ROOT_DIR:-$(brew --prefix mysql@8.4)}
  readline=${READLINE_ROOT:-$(brew --prefix readline)}
  openssl=${OPENSSL_ROOT_DIR:-$(brew --prefix openssl@3)}
  platform=(-DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++
    -DCMAKE_EXE_LINKER_FLAGS=-Wl,-headerpad_max_install_names
    -DOPENSSL_ROOT_DIR="$openssl" -DMYSQL_INCLUDE_DIR="$mysql/include/mysql"
    -DMYSQL_LIBRARY="$mysql/lib/libmysqlclient.dylib" -DMYSQL_EXECUTABLE="$mysql/bin/mysql"
    -DREADLINE_INCLUDE_DIR="$readline/include" -DREADLINE_LIBRARY="$readline/lib/libreadline.dylib")
  jobs=${JOBS:-$(sysctl -n hw.ncpu)}
else
  platform=(-DCMAKE_C_COMPILER=clang-18 -DCMAKE_CXX_COMPILER=clang++-18)
  jobs=${JOBS:-$(nproc)}
fi
if command -v ccache >/dev/null; then
  platform+=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
fi
cmake -S src -B build -G Ninja \
  -DCMAKE_INSTALL_PREFIX=/opt/azerothcore -DCMAKE_BUILD_TYPE=Release \
  "${platform[@]}" \
  -DAPPS_BUILD=all -DTOOLS_BUILD=none -DSCRIPTS=static -DMODULES=static \
  -DBUILD_TESTING=OFF -DUSE_COREPCH=ON -DUSE_SCRIPTPCH=ON
loader=build/modules/gen_scriptloader/static/ModulesLoader.cpp
while read -r repo _; do
  name=${repo##*/}
  grep -Fq "Add${name//-/_}Scripts();" "$loader"
done < modules.lock
grep -Fq 'Addmod_zulaman_rebornScripts();' "$loader"
# Check all three groups before starting the expensive compilation.
grep -Fq 'ZA10 swipe check:' src/src/server/game/Spells/Spell.cpp
grep -Fq 'ZA10 hatchery:' src/src/server/scripts/EasternKingdoms/ZulAman/boss_janalai.cpp
grep -Fq 'ZA25::Active' src/modules/mod-playerbots/src/Ai/Raid/ZA/ZAActions.cpp
test "$jobs" -gt 0
cmake --build build --parallel "$jobs"
DESTDIR="$PWD/stage" cmake --install build
if command -v ccache >/dev/null; then ccache --show-stats; fi
