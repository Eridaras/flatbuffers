#!/usr/bin/env bash
set -euo pipefail
cc="$1"
root=$PWD
for variant in base v3 patched; do
  dir=$(mktemp -d)
  cp "bins/$cc-$variant" "$dir/flatc"
  (cd "$dir" && zip -q package.zip flatc && unzip -p package.zip flatc > extracted && cmp flatc extracted && chmod +x extracted)
  stat -c '%s' "$dir/package.zip" > "results/$cc-$variant.zip.bytes"
  bash outputs.sh "$dir/extracted" > "results/$cc-$variant.sha"
  bash dart.sh "$dir/extracted" >> "results/$cc-$variant.sha"
  test "$(wc -l < "results/$cc-$variant.sha")" -eq 95
done
cmp "results/$cc-v3.sha" "results/$cc-patched.sha"
cmp "results/$cc-base.sha" "results/$cc-patched.sha"
dir=$(mktemp -d)
tar xf src.tar -C "$dir"
cd "$dir"
patch -p1 < "$root/flatbuffers-linux.patch"
CXX="$cc" cmake -G 'Unix Makefiles' -DCMAKE_BUILD_TYPE=Release -DFLATBUFFERS_STRICT_MODE=ON -DFLATBUFFERS_STATIC_FLATC=ON -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DFLATBUFFERS_HARDEN_LINUX_FLATC=ON .
make -j3 >build.log 2>&1 || { tail -30 build.log; exit 1; }
./flattests | tee "$root/results/$cc-flattests.log"
bash "$root/check.sh" | tee -a "$root/results/$cc-flattests.log"
