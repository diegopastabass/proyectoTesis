"""Junta varias medallas ya exportadas en una sola escena, para compararlas en Blender.

Blender --background --factory-startup --python lineup.py -- base.blend carpeta_glb salida.blend columnas id id ...
De base.blend (cualquier medalla suelta) salen las luces, la cámara y los reflejos.
"""
import sys
from pathlib import Path

import bpy

base, folder, target, columns, *ids = sys.argv[sys.argv.index("--") + 1:]
columns, rows = int(columns), -(-len(ids) // int(columns))
GAP = 2.25

bpy.ops.wm.open_mainfile(filepath=str(Path(base).resolve()))
scene = bpy.context.scene
for obj in [o for o in scene.objects if o.type == "MESH"]:
    bpy.data.objects.remove(obj)
for k, name in enumerate(ids):
    before = set(scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(Path(folder).resolve() / f"{name}.glb"))
    obj = next(o for o in scene.objects if o not in before and o.type == "MESH")
    obj.name = f"GEO_Medal_{name}"
    obj.location = ((k % columns - (columns - 1) / 2) * GAP, ((rows - 1) / 2 - k // columns) * GAP, 0)
# El estudio crece con la escena: más lejos y más grande, con la misma luz sobre cada medalla.
grow = max(columns, rows)
for obj in scene.objects:
    if obj.type == "LIGHT":
        obj.location *= grow
        obj.data.size *= grow
        obj.data.size_y *= grow
        obj.data.energy *= grow ** 2
scene.camera.location = (0, 0, 9 * grow)
scene.render.resolution_x, scene.render.resolution_y = 400 * columns, 400 * rows
bpy.data.orphans_purge(do_recursive=True)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(target).resolve()), compress=True)
scene.cycles.samples = 16
scene.render.filepath = str(Path(target).resolve().with_suffix(".png"))
bpy.ops.render.render(write_still=True)
