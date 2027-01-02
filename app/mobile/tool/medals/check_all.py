"""Revisa lo que dejó make_all.py: que estén todas, que cada .glb se pueda usar en la app y que
las medallas del mismo rango compartan borde y materiales.

python check_all.py carpeta
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from catalog import MEDALS
from PIL import Image

out, bad, total = Path(sys.argv[1]), [], 0
looks, sizes = {}, []
for name, m in MEDALS.items():
    try:
        raw = (out / "glb" / f"{name}.glb").read_bytes()
        magic, _, length = struct.unpack("<4sII", raw[:12])
        size, _ = struct.unpack("<II", raw[12:20])
        doc = json.loads(raw[20:20 + size])
        start = 28 + size
        if magic != b"glTF" or length != len(raw):
            bad.append(f"{name}: archivo cortado")
        if doc.get("extensionsUsed"):
            bad.append(f"{name}: usa extensiones {doc['extensionsUsed']}")
        tris = 0
        for part in doc["meshes"][0]["primitives"]:
            if not {"POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0"} <= part["attributes"].keys():
                bad.append(f"{name}: faltan atributos")
            tris += doc["accessors"][part["indices"]]["count"] // 3
            a = doc["accessors"][part["attributes"]["POSITION"]]
            view = doc["bufferViews"][a["bufferView"]]
            points = np.frombuffer(raw, "<f4", a["count"] * 3, start + view.get("byteOffset", 0) + a.get("byteOffset", 0))
            if not np.isfinite(points).all() or np.abs(points).max() > 1.1:
                bad.append(f"{name}: puntos fuera de la medalla")
        total += tris
        sizes.append(len(raw) / 1e6)
        look = json.dumps([[x["name"], x["pbrMetallicRoughness"].get("metallicFactor", 1)] for x in doc["materials"]])
        looks.setdefault(m.finish, set()).add(look)
        for view in ("front", "back"):
            alpha = np.asarray(Image.open(out / view / f"{name}.png").convert("RGBA"))[..., 3] > 128
            if not 0.45 < alpha.mean() < 0.75:
                bad.append(f"{name}: imagen {view} vacía o mal encuadrada ({alpha.mean():.2f})")
    except (OSError, ValueError, KeyError, struct.error) as e:
        bad.append(f"{name}: {e!r}")
extra = {f.stem for f in (out / "glb").glob("*.glb")} - MEDALS.keys()
bad += [f"{k}: {len(v)} juegos de materiales distintos" for k, v in looks.items() if len(v) > 1]
bad += [f"sobra {x}" for x in sorted(extra)]
if sizes:
    print(f"{len(sizes)} de {len(MEDALS)} medallas, {total / len(sizes) / 1000:.0f} mil triángulos en promedio, {min(sizes):.1f} a {max(sizes):.1f} MB, {sum(sizes):.0f} MB en total")
print("\n".join(bad) or "todo en orden")
sys.exit(bool(bad))
