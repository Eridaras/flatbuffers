set -euo pipefail
export LC_ALL=C
elf=$(readelf -Whld flatc)
if ! grep -Eq 'Type:[[:space:]]+DYN' <<< "$elf" ||
   ! grep -Eq 'FLAGS_1.*\bPIE\b' <<< "$elf" ||
   grep -Eq 'INTERP|NEEDED' <<< "$elf"; then
  echo "::error::Expected a static PIE flatc executable"
  exit 1
fi
python3 - <<'PYTHON'
import json, shlex
with open("compile_commands.json") as db:
    commands = [shlex.split(entry["command"]) for entry in json.load(db)]
flatc = [args for args in commands if any("CMakeFiles/flatc.dir/" in arg for arg in args)]
required = {"-D_GLIBCXX_ASSERTIONS", "-D_FORTIFY_SOURCE=3", "-fstack-protector-strong"}
if not flatc or not all(required.issubset(args) for args in flatc):
    raise SystemExit("Missing Linux hardening options for flatc")
print(f"Verified hardening options in {len(flatc)} flatc compile commands")
PYTHON
