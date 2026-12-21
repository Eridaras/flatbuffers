from pathlib import Path
import json, shlex, subprocess
root=Path.cwd()
commands=json.loads((root/'compile_commands.json').read_text())
count=0
for command in commands:
    args=shlex.split(command['command'])
    if not any('CMakeFiles/flatc.dir/' in a for a in args):
        continue
    flags=args[:args.index('-o')]
    result=subprocess.check_output(flags+['-x','c++','-fsyntax-only','-'],cwd=command['directory'],input="""
#include <vector>
#if __USE_FORTIFY_LEVEL != 3
#error Unexpected Fortify level
#endif
#ifndef _GLIBCXX_ASSERTIONS
#error Missing assertions
#endif
#ifndef __SSP_STRONG__
#error Missing stack protector
#endif
""",text=True)
    count+=1
assert count==37
print(count,'passed',flush=True)
