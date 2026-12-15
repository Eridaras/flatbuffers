"""Paired flatc benchmark. Run after build.sh on an otherwise idle Linux host."""
import csv, hashlib, os, random, statistics, subprocess, sys, tempfile, time, zipfile
from pathlib import Path
cc=sys.argv[1]
res=Path("results")
apps={v:Path('bins',cc+'-'+v).resolve() for v in ['base','patched']}
rng=random.Random(20261215)
def median(a): return statistics.median(a)
def change(pairs):
    return 100*(median([p[1] for p in pairs])/median([p[0] for p in pairs])-1)
def ci(pairs):
    vals=sorted(change(rng.choices(pairs,k=len(pairs))) for _ in range(3000))
    return vals[75],vals[2924]
def summary(text):
    print(text,flush=True)
    with (res/(cc+'-summary.txt')).open('a') as f:print(text,file=f)
(res/(cc+'-summary.txt')).write_text('')
with tempfile.TemporaryDirectory() as td, (res/(cc+'-runtime.csv')).open('w') as raw:
    tmp=Path(td)
    for v,p in apps.items():
        z=tmp/'app.zip'
        with zipfile.ZipFile(z,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as f:f.write(p,'flatc')
        summary(f'{v} ELF={p.stat().st_size} ZIP={z.stat().st_size} SHA256={hashlib.sha256(p.read_bytes()).hexdigest()}')
    w=csv.writer(raw)
    w.writerow(['tables','pair','first','base_ms','patched_ms','base_peak_kib','patched_peak_kib'])
    for n in (1,100,1000):
        src=tmp/'schema.fbs'
        src.write_text('namespace Bench;\n'+''.join('table Item%d { id:ulong; name:string; coords:[double]; active:bool; }\n'%i for i in range(n)))
        out=tmp/'schema_generated.h'
        ref=None
        def run(v,measure_mem=False):
            out.unlink(missing_ok=True)
            cmd=[str(apps[v]),'--cpp','-o',td,str(src)]
            if measure_mem:cmd=['/usr/bin/time','-f','%M','-o',str(tmp/'mem')]+cmd
            start=time.perf_counter_ns()
            subprocess.run(cmd,check=True)
            elapsed=(time.perf_counter_ns()-start)/1e6
            digest=hashlib.sha256(out.read_bytes()).hexdigest()
            if ref is not None and digest!=ref:raise RuntimeError("output mismatch")
            if measure_mem:return int((tmp/'mem').read_text())
            return elapsed,digest
        for _ in range(4):
            for v in apps: _,ref=run(v)
        timings=[];mem=[]
        order=['base','patched']*20
        rng.shuffle(order)
        for i,first in enumerate(order):
            seq=[first,'base' if first=='patched' else 'patched']
            t={v:run(v)[0] for v in seq}
            m={v:run(v,True) for v in reversed(seq)}
            timings.append([t['base'],t['patched']])
            mem.append([m['base'],m['patched']])
            w.writerow([n,i+1,first,*timings[-1],*mem[-1]])
        lo,hi=ci(timings)
        a,b=[median(s) for s in zip(*timings)]
        x,y=[median(s) for s in zip(*mem)]
        summary(f'{n} tables: {a:.3f} -> {b:.3f} ms ({change(timings):+.2f}%, bootstrap 95% [{lo:+.2f}, {hi:+.2f}]); RSS {x} -> {y} KiB; matches {ref}')
with (res/(cc+'-build.csv')).open() as f:rows=list(csv.DictReader(f))
a,b=[median([float(r['seconds']) for r in rows if r['variant']==v]) for v in apps]
summary(f'Build medians ({len(rows)//2} per variant): {a:.2f} -> {b:.2f} s ({100*(b/a-1):+.2f}%)')
