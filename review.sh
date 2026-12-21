#!/usr/bin/env bash
set -euo pipefail
cc=$1
mode=$2
root=$PWD
mkdir results
out=$root/results
exec > >(tee "$out/review.log") 2>&1
uname -m
lscpu | grep 'Model name'
"$cc" --version | head -1
cmake --version | head -1
src=$(mktemp -d)
tar xf src.tar -C "$src"
cd "$src"
patch -p1 < "$root/flatbuffers-linux.patch"
export CXX=$cc
opts=(-DCMAKE_BUILD_TYPE=Release -DFLATBUFFERS_STRICT_MODE=ON -DFLATBUFFERS_STATIC_FLATC=ON -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DFLATBUFFERS_HARDEN_LINUX_FLATC=ON)
if [[ "$mode" == inherited ]]; then
  generator=Ninja
  cmake -G Ninja -S . -B /tmp/posted "${opts[@]}" -DCMAKE_CXX_FLAGS=-D_FORTIFY_SOURCE=2
  if cmake --build /tmp/posted --target flatc -j1 > "$out/original.log" 2>&1; then exit 1; fi
  grep -m1 'error:.*FORTIFY_SOURCE.*redefined' "$out/original.log"
  opts+=('-DCMAKE_CXX_FLAGS=-D_FORTIFY_SOURCE=2 -U_GLIBCXX_ASSERTIONS')
else
  generator='Unix Makefiles'
fi
patch -p1 < "$root/correction.patch"
cmake -G "$generator" "${opts[@]}" .
cmake --build . -j3 > "$out/build.log" 2>&1 || { tail -40 "$out/build.log"; exit 1; }
./flattests
./flatc --version
bash "$root/check.sh"
python3 "$root/effective.py"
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
bash outputs.sh "$src/extracted" > "$out/generated.sha"
bash dart.sh "$src/extracted" >> "$out/generated.sha"
cmp reference.sha "$out/generated.sha"
echo 'PASS 95 outputs including 10 Dart files'
