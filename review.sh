#!/usr/bin/env bash
set -euo pipefail
cc=$1
mode=$2
root=$PWD
mkdir results
out=$root/results
exec > >(tee "$out/review.log") 2>&1
test "$(uname -m)" = x86_64
test "$RUNNER_ARCH" = X64
uname -m
lscpu | grep 'Model name'
"$cc" --version | head -1
cmake --version | head -1
src="$root/proposed"
test "$(git -C "$src" rev-parse HEAD)" = 7d7bd818f303607beba5e9b4d790c762ae173794
git -C "$src" rev-parse HEAD | tee "$out/commit.txt"
git -C "$src" archive HEAD > src.tar
mkdir build-flatc
cd build-flatc
build=$PWD
export CXX=$cc
opts=(-DCMAKE_BUILD_TYPE=Release -DFLATBUFFERS_STRICT_MODE=ON -DFLATBUFFERS_STATIC_FLATC=ON -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DFLATBUFFERS_HARDEN_LINUX_FLATC=ON)
if [[ "$mode" == inherited ]]; then
  generator=Ninja
  opts+=('-DCMAKE_CXX_FLAGS=-D_FORTIFY_SOURCE=2 -U_GLIBCXX_ASSERTIONS')
else
  generator='Unix Makefiles'
fi
cmake -G "$generator" "${opts[@]}" "$src"
cmake --build . -j3 > "$out/build.log" 2>&1 || { tail -40 "$out/build.log"; exit 1; }
./flattests
./flatc --version
bash "$root/check.sh"
python3 "$root/effective.py"
if [[ "$mode" == inherited ]]; then
  python3 "$root/release-guard.py" | tee "$out/guard.log"
fi
bash "$root/count.sh" > "$out/objects.txt"
readelf -Whld flatc > "$out/elf.txt"
zip -q package.zip flatc
unzip -p package.zip flatc > extracted
cmp flatc extracted
chmod +x extracted
cp extracted altered
echo x >> altered
if cmp -s flatc altered; then exit 1; fi
cd "$root"
bash outputs.sh "$build/extracted" > "$out/generated.sha"
bash dart.sh "$build/extracted" >> "$out/generated.sha"
cmp reference.sha "$out/generated.sha"
echo 'PASS 95 outputs including 10 Dart files'
