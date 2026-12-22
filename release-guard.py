"""Exercise the compile-time guard using the exact flatc.cpp compile flags."""
import json
import shlex
import subprocess

with open("compile_commands.json") as db:
    commands = json.load(db)
unit = next(row for row in commands if row["file"].endswith("/src/flatc.cpp")
            and "CMakeFiles/flatc.dir/" in row["command"])
args = shlex.split(unit["command"])
flags = args[:args.index("-o")]
cases = [
    ("Debug / no optimization", ["-O0", "-g"], "requires optimization"),
    ("Fortify 2", ["-U_FORTIFY_SOURCE", "-D_FORTIFY_SOURCE=2"], "requires optimization"),
    ("assertions disabled", ["-U_GLIBCXX_ASSERTIONS"], "requires libstdc++ assertions"),
    ("stack protection disabled", ["-fno-stack-protector"], "requires strong stack protection"),
    ("Debug with the hardening option disabled",
     ["-UFLATBUFFERS_HARDEN_LINUX_FLATC", "-U_FORTIFY_SOURCE", "-O0", "-g"], None),
]
for name, extra, diagnostic in cases:
    result = subprocess.run(flags + extra + ["-fsyntax-only", unit["file"]],
                            cwd=unit["directory"], capture_output=True, text=True)
    if diagnostic:
        assert result.returncode != 0 and diagnostic in result.stderr, result.stderr
        print(name, "rejected as expected")
    else:
        assert result.returncode == 0, result.stderr
        print(name, "compiled as expected")
