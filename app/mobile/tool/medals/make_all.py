"""Genera las medallas de catalog.py: la malla y, con Blender, el .glb y las imágenes.

python make_all.py carpeta [--only id,id] [--views front] [--size 512] [--samples 24] [--export] [--jobs 2]
Necesita shapely, numpy y fonttools en el mismo Python. Cada malla queda en carpeta/mallas.
"""
import argparse
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from catalog import MEDALS

HERE = Path(__file__).resolve().parent
BLENDER = "/Applications/Blender.app/Contents/MacOS/Blender"

p = argparse.ArgumentParser()
p.add_argument("out")
p.add_argument("--only", default="")
p.add_argument("--views", default="front")
p.add_argument("--size", default="512")
p.add_argument("--samples", default="24")
p.add_argument("--export", action="store_true")
p.add_argument("--jobs", type=int, default=2)
args = p.parse_args()
out = Path(args.out).resolve()
(out / "mallas").mkdir(parents=True, exist_ok=True)


def run(name, command):
    r = subprocess.run(command, capture_output=True, text=True, cwd=HERE)
    if r.returncode:
        print(f"FALLA {name}:", (r.stdout + r.stderr).strip()[-600:], flush=True)
    return r.returncode == 0


def mesh(name):
    return name if run(name, [sys.executable, "-B", "medal_mesh.py", name, str(out / "mallas" / f"{name}.npz")]) else None


def render(name):
    if name is None:
        return False
    work = out / "trabajo" / name
    command = [BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", "build_medal.py", "--",
               str(out / "mallas" / f"{name}.npz"), str(work), "--rank", MEDALS[name].finish, "--views", args.views, "--size", args.size, "--samples", args.samples]
    ok = run(name, command + (["--export", "--name", name] if args.export else []))
    for f in work.glob("*") if ok else ():
        folder = out / ("glb" if f.suffix == ".glb" else f.stem)
        folder.mkdir(exist_ok=True)
        shutil.move(f, folder / (name + f.suffix))
    return ok


names = args.only.split(",") if args.only else list(MEDALS)
# Las mallas usan un núcleo cada una; Blender, la tarjeta gráfica: pocos a la vez.
with ThreadPoolExecutor(4) as cpu, ThreadPoolExecutor(args.jobs) as gpu:
    done = list(gpu.map(render, cpu.map(mesh, names)))
shutil.rmtree(out / "trabajo", ignore_errors=True)
print(f"listas {sum(done)} de {len(names)}")
sys.exit(0 if all(done) else 1)
