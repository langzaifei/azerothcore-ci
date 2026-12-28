#!/usr/bin/env bash
# Shared by Ubuntu source builds and Actions, from the workspace containing ci/ and src/.
set -euo pipefail
compiler=(-DCMAKE_C_COMPILER=clang-18 -DCMAKE_CXX_COMPILER=clang++-18)
if [[ $(uname) == Darwin ]]; then
  mysql=$(brew --prefix mysql@8.4)
  readline=$(brew --prefix readline)
  compiler=(-DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++
    -DCMAKE_EXE_LINKER_FLAGS=-Wl,-headerpad_max_install_names
    -DOPENSSL_ROOT_DIR="$(brew --prefix openssl@3)" -DMYSQL_ADD_INCLUDE_PATH="$mysql/include/mysql"
    -DMYSQL_LIBRARY="$mysql/lib/libmysqlclient.dylib" -DREADLINE_INCLUDE_DIR="$readline/include"
    -DREADLINE_LIBRARY="$readline/lib/libreadline.dylib")
fi
cmake -S src -B build -G Ninja \
  -DCMAKE_INSTALL_PREFIX=/opt/azerothcore -DCMAKE_BUILD_TYPE=Release \
  "${compiler[@]}" \
  -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache \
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
jobs=${JOBS:-$(nproc)}
test "$jobs" -gt 0
cmake --build build --parallel "$jobs"
DESTDIR="$PWD/stage" cmake --install build
ccache --show-stats
