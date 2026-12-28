#!/usr/bin/env bash
# Shared by Ubuntu source builds and Actions, from the workspace containing ci/ and src/.
set -euo pipefail
cmake -S src -B build -G Ninja \
  -DCMAKE_INSTALL_PREFIX=/opt/azerothcore -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=clang-18 -DCMAKE_CXX_COMPILER=clang++-18 \
  -DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache \
  -DAPPS_BUILD=all -DTOOLS_BUILD=none -DSCRIPTS=static -DMODULES=static \
  -DBUILD_TESTING=OFF -DUSE_COREPCH=ON -DUSE_SCRIPTPCH=ON
loader=build/modules/gen_scriptloader/static/ModulesLoader.cpp
while read -r repo _; do
  name=${repo##*/}
  grep -Fq "Add${name//-/_}Scripts();" "$loader"
done < modules.lock
grep -Fq 'Addmod_zulaman_rebornScripts();' "$loader"
test "$(find build/za25-generated -name '*.cpp' | wc -l)" -eq 14
jobs=${JOBS:-$(nproc)}
test "$jobs" -gt 0
cmake --build build --parallel "$jobs"
DESTDIR="$PWD/stage" cmake --install build
ccache --show-stats
