set -euo pipefail
root=$PWD
app="$1"
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
cd "$folder"
tar xf "$root/src.tar"
mkdir gen
"$app" --cpp --python --rust --ts --java --go -I tests/include_test -o gen tests/monster_test.fbs
"$app" -b --schema -I tests/include_test -o gen tests/monster_test.fbs
"$app" -b -I tests/include_test -o gen tests/monster_test.fbs tests/monsterdata_test.json
"$app" -t -I tests/include_test -o gen tests/monster_test.fbs -- gen/monsterdata_test.mon
find gen -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum
