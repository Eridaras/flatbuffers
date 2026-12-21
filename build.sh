#!/usr/bin/env bash
set -euo pipefail
cc=$1
rounds=$2
mkdir -p results bins
{ uname -m; "$cc" --version |head -1; cmake --version|head -1; lscpu |grep 'Model name' || true; } >results/"$cc"-host.txt
echo 'round,order,variant,seconds,peak_child_kib' >results/"$cc"-build.csv
root=$PWD
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
for ((r=1;r<=rounds;r++)); do
 order=(base patched)
 if ((r%2==0)); then order=(patched base); fi
 i=0
 for variant in "${order[@]}"; do
   i=$((i+1))
   mkdir "$scratch/src"; cd "$scratch/src"
   tar xf "$root/src.tar"
   patch -p1 < "$root/flatbuffers-linux.patch"
   if [[ "$variant" == patched ]]; then
     patch -p1 < "$root/correction.patch"
   fi
   extra=(-DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DFLATBUFFERS_HARDEN_LINUX_FLATC=ON)
   CXX="$cc" cmake -G 'Unix Makefiles' -DCMAKE_BUILD_TYPE=Release -DFLATBUFFERS_STRICT_MODE=ON -DFLATBUFFERS_STATIC_FLATC=ON "${extra[@]}" . >config.log
   echo "$cc round $r $variant"
   /usr/bin/time -o "$root/results/$cc-build.csv" -a -f "$r,$i,$variant,%e,%M" make -j"${JOBS:-2}" flatc >build.log 2>&1 || { tail -20 build.log; exit 1; }
   ./flatc --version
   readelf -Whld flatc > "$root/results/$cc-$variant.elf.txt"
   bash "$root/check.sh"
   zip -q app.zip flatc
   stat -c %s app.zip > "$root/results/$cc-$variant.zip.bytes"
   bash "$root/count.sh" > "$root/results/$cc-$variant-$r.symbols"
   sha256sum flatc > "$root/results/$cc-$variant-$r.digest"
   cp flatc "$root/bins/$cc-$variant"
   cd "$root"; rm -rf "$scratch/src"
 done
done
