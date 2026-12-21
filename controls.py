"""Exercise the effective hardening settings using the target's own flags."""
import json
from pathlib import Path
import shlex
import subprocess
import sys

cc = sys.argv[1]
source = Path("upstream").resolve()
results = Path("results")
results.mkdir(exist_ok=True)

def configure(name, flags="", mode="Release", options=(), error=None):
    build = Path("cases") / name
    command = ["cmake", "-S", str(source), "-B", str(build), "-G", "Ninja",
               "-DCMAKE_CXX_COMPILER=" + cc, "-DCMAKE_BUILD_TYPE=" + mode,
               "-DCMAKE_CXX_FLAGS=" + flags, "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON",
               "-DFLATBUFFERS_STRICT_MODE=ON", "-DFLATBUFFERS_STATIC_FLATC=ON",
               "-DFLATBUFFERS_HARDEN_LINUX_FLATC=ON", *options]
    proc = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if error:
        assert proc.returncode and error in proc.stdout, proc.stdout
        print(name, "rejected as expected")
        return
    assert proc.returncode == 0, proc.stdout
    commands = json.loads((build / "compile_commands.json").read_text())
    return next(shlex.split(c["command"]) for c in commands if "CMakeFiles/flatc.dir/" in c["command"])

def check(name, args, level, assertions):
    flags = args[:args.index("-o")]
    run = subprocess.run(flags + ["-E", "-dM", "-x", "c++", "-"],
                         text=True, input="#include <vector>\n", capture_output=True, check=True)
    defs = run.stdout.splitlines()
    assert f"#define __USE_FORTIFY_LEVEL {level}" in defs, name
    assert any(line.startswith("#define _GLIBCXX_ASSERTIONS ") for line in defs) == assertions, name
    if name != "off":
        assert any(line.startswith("#define __SSP_STRONG__ ") for line in defs)
    print(name, "glibc level", level, "assertions", assertions)

subprocess.run(["patch", "-d", source, "-p1"], input=Path("flatbuffers-linux.patch").read_bytes(), check=True)
check("original-assertions", configure("original-assertions", "-U_GLIBCXX_ASSERTIONS"), 3, False)
subprocess.run(["patch", "-d", source, "-p1"], input=Path("correction.patch").read_bytes(), check=True)
for name, options, error in [
    ("no-flatc", ["-DFLATBUFFERS_BUILD_FLATC=OFF"], "Hardening flatc requires"),
    ("nonstatic", ["-DFLATBUFFERS_STATIC_FLATC=OFF"], "Hardened flatc requires")]:
    configure(name, options=options, error=error)
check("off", configure("off", "-D_FORTIFY_SOURCE=2 -U_GLIBCXX_ASSERTIONS",
                        options=["-DFLATBUFFERS_HARDEN_LINUX_FLATC=OFF"]), 2, False)
check("inherited", configure("inherited", "-D_FORTIFY_SOURCE=2 -U_GLIBCXX_ASSERTIONS"), 3, True)
for name, mode, options in [("debug","Debug",[]), ("empty","",[]),
                            ("unoptimized","Release",["-DCMAKE_CXX_FLAGS_RELEASE=-O0"])]:
    check(name, configure(name, mode=mode, options=options), 0, True)
    proc = subprocess.run([sys.executable, str(Path("effective.py").resolve())],
                          cwd=Path("cases") / name, text=True, capture_output=True)
    assert proc.returncode and "Unexpected Fortify level" in proc.stderr, proc.stderr
    print(name, "rejected by the effective settings probe")
print("All controls passed")
