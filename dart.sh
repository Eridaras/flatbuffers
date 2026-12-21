set -eu
root=$PWD
tool="$1"
dir=$(mktemp -d)
cd "$dir"
tar xf "$root/src.tar"
mkdir out
for f in tests/monster_test.fbs tests/cross_namespace_pack_test.fbs tests/long_namespace.fbs tests/longer_namespace.fbs tests/namespace_test/*.fbs; do
 "$tool" --dart -I tests/include_test -I tests/namespace_test -o "out/$(basename "$f")" "$f"
done
grep -hE '^import .* as ' $(find out -name '*.dart') | head -10 >&2
find out -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum
