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
 order=(base v3 patched)
 if ((r%2==0)); then order=(patched v3 base); fi
 i=0
 for variant in "${order[@]}"; do
   i=$((i+1))
   mkdir "$scratch/src"; cd "$scratch/src"
   tar xf "$root/src.tar"
   extra=()
   if [[ "$variant" != base ]]; then
     patch_file=flatbuffers-linux.patch
     check=check.sh
     if [[ "$variant" == v3 ]]; then patch_file=flatbuffers-v3.patch; check=check-v3.sh; fi
     patch -p1 < "$root/$patch_file"
     extra=(-DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DFLATBUFFERS_HARDEN_LINUX_FLATC=ON)
   fi
   CXX="$cc" cmake -G 'Unix Makefiles' -DCMAKE_BUILD_TYPE=Release -DFLATBUFFERS_STRICT_MODE=ON -DFLATBUFFERS_STATIC_FLATC=ON "${extra[@]}" . >config.log
   echo "$cc round $r $variant"
   /usr/bin/time -o "$root/results/$cc-build.csv" -a -f "$r,$i,$variant,%e,%M" make -j"${JOBS:-2}" flatc >build.log 2>&1 || { tail -20 build.log; exit 1; }
   ./flatc --version
   readelf -Whld flatc > "$root/results/$cc-$variant.elf.txt"
   if [[ "$variant" != base ]]; then
     grep -q 'FLAGS_1.*PIE' "$root/results/$cc-$variant.elf.txt"
     bash "$root/$check"
   else
     grep -Eq 'Type:[[:space:]]+EXEC' "$root/results/$cc-$variant.elf.txt"
   fi
   bash "$root/count.sh" > "$root/results/$cc-$variant-$r.symbols"
   sha256sum flatc > "$root/results/$cc-$variant-$r.digest"
   cp flatc "$root/bins/$cc-$variant"
   cd "$root"; rm -rf "$scratch/src"
 done
done
