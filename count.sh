set -eu
find CMakeFiles/flatc.dir -name '*.o' -exec nm -u -A {} + | awk '/__stack_chk_fail|__glibcxx_assert_fail|__[a-zA-Z0-9_]+_chk$/{print $1,$NF}' | sort
