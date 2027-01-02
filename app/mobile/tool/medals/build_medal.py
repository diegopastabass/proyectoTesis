"""Arma la medalla en Blender: materiales, luces, imágenes de revisión, .blend y .glb.

    Blender --background --factory-startup --python build_medal.py -- \
        piezas.npz carpeta [--rank gold] [--views front,back,left,edge,macro] [--size 900] [--samples 64] [--export]

Materiales (skill `materials`): tres maestros compartidos. El color va por vértice, así que
el oro, el acero de los discos y los siete esmaltes no necesitan un material cada uno.
"""
import argparse
import math
import sys
import unicodedata
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from finishes import FINISHES  # noqa: E402

SCALE = 0.01  # 200 unidades del dibujo → 2 de Blender.


def arguments():
    p = argparse.ArgumentParser()
    p.add_argument("pieces")
    p.add_argument("out")
    p.add_argument("--rank", default="gold", choices=list(FINISHES))
    p.add_argument("--name", help="nombre de los archivos; si falta, medalla-rango-pecho")
    p.add_argument("--views", default="front")
    p.add_argument("--size", type=int, default=900)
    p.add_argument("--samples", type=int, default=64)
    p.add_argument("--export", action="store_true")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def wear_maps(wear, size=1024):
    """Rayones finos y pátina suave: un mapa de rugosidad (verde) y metal (azul), y otro de normales."""
    rng = np.random.default_rng(7)

    def cloud(cells):
        g = rng.random((cells + 1, cells + 1))
        t = np.linspace(0, cells, size, endpoint=False)
        i, f = t.astype(int), t % 1
        f = f * f * (3 - 2 * f)
        a = g[i][:, i] * (1 - f) + g[i][:, i + 1] * f
        b = g[i + 1][:, i] * (1 - f) + g[i + 1][:, i + 1] * f
        return a * (1 - f[:, None]) + b * f[:, None]

    haze = cloud(5) * 0.5 + cloud(14) * 0.3 + cloud(40) * 0.2
    lines = np.zeros((size, size))
    for _ in range(int(900 * wear)):
        x, y = rng.random(2) * size
        a = rng.normal(0.7, 0.9)
        length, bend, depth = rng.exponential(70) + 12, rng.normal(0, 0.004), rng.random() ** 2.2
        t = np.arange(0, length, 0.5)
        ang = a + bend * t
        px = (x + np.cumsum(np.cos(ang)) * 0.5).astype(int) % size
        py = (y + np.cumsum(np.sin(ang)) * 0.5).astype(int) % size
        lines[py, px] = np.maximum(lines[py, px], depth * np.sin(np.pi * t / length))
    soft = (lines + np.roll(lines, 1, 0) + np.roll(lines, 1, 1) + np.roll(lines, -1, 0) + np.roll(lines, -1, 1)) / 3
    soft = np.clip(soft, 0, 1)

    rough = np.clip(0.80 + 0.35 * (haze - 0.5) * 2 * wear + 0.20 * soft, 0, 1)
    rm = np.ones((size, size, 4), np.float32)
    rm[..., 0], rm[..., 1], rm[..., 2] = 1, rough, 1

    dy, dx = np.gradient(-soft)
    n = np.dstack([-dx * 0.55, -dy * 0.55, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nm = np.ones((size, size, 4), np.float32)
    nm[..., :3] = n * 0.5 + 0.5

    out = []
    for name, data in (("TEX_Metal_RoughMetal", rm), ("TEX_Metal_Normal", nm)):
        img = bpy.data.images.new(name, size, size)
        img.colorspace_settings.name = "Non-Color"
        img.pixels.foreach_set(data.ravel())
        img.pack()
        out.append(img)
    return out


def principled(name, metallic, roughness, **inputs):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    for key, value in inputs.items():
        bsdf.inputs[key.replace("_", " ")].default_value = value
    color = nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Color"
    links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
    return mat, nodes, links, bsdf


def materials(finish):
    rough_img, normal_img = wear_maps(finish.wear)
    tag = finish.key.capitalize()

    def metal(name, roughness, bump):
        mat, nodes, links, bsdf = principled(name, finish.metal, roughness)
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = rough_img
        split = nodes.new("ShaderNodeSeparateColor")
        mul = nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = roughness
        links.new(tex.outputs["Color"], split.inputs["Color"])
        links.new(split.outputs["Green"], mul.inputs[0])
        links.new(mul.outputs["Value"], bsdf.inputs["Roughness"])
        ntex = nodes.new("ShaderNodeTexImage")
        ntex.image = normal_img
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = bump
        links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        return mat

    enamel, *_ = principled(f"MAT_Enamel_{tag}", 0.0, finish.enamel, IOR=1.55)
    stone, *_ = principled(f"MAT_Gem_{tag}", 0.6, 0.04)
    return {
        "MAT_Metal_Polished": metal(f"MAT_Metal_{tag}Polished", finish.polished, 0.5),
        "MAT_Metal_Matte": metal(f"MAT_Metal_{tag}Matte", finish.matte, 0.35),
        "MAT_Enamel_Color": enamel,
        "MAT_Gem_Faceted": stone,
    }


def medal(path, finish):
    data = np.load(path)
    names = [str(n) for n in data["materials"]]
    mats = materials(finish)
    v, f = data["v"] * SCALE, data["f"]
    mesh = bpy.data.meshes.new(f"GEO_Medal_{finish.key.capitalize()}_Chest")
    mesh.from_pydata(v.tolist(), [], f.tolist())
    for n in names:
        mesh.materials.append(mats[n])
    mesh.polygons.foreach_set("material_index", data["m"].astype(np.int32))
    col = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", np.column_stack([data["c"], np.ones(len(v))]).astype(np.float32).ravel())
    uv = mesh.uv_layers.new(name="UVMap")
    loops = np.empty(len(mesh.loops), np.int32)
    mesh.loops.foreach_get("vertex_index", loops)
    # Proyección desde el frente; la altura corre un poco la textura para que el canto no se estire.
    flat = np.column_stack([v[:, 0] * 0.5 + 0.5 + v[:, 2] * 0.5, v[:, 1] * 0.5 + 0.5 + v[:, 2] * 0.35])
    uv.data.foreach_set("uv", flat[loops].astype(np.float32).ravel())
    mesh.polygons.foreach_set("use_smooth", np.ones(len(f), bool))
    # Las normales vienen calculadas desde la forma; ver ring_normals en medal_mesh.py.
    mesh.normals_split_custom_set_from_vertices(data["n"].tolist())
    obj = bpy.data.objects.new(f"GEO_Medal_{finish.key.capitalize()}_Chest", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def studio(scene):
    """Reflejos del HDRI de estudio que trae Blender y cinco cajas de luz."""
    world = bpy.data.worlds.new("WORLD_Studio")
    scene.world = world
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    env = nodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(str(Path(bpy.utils.resource_path("LOCAL")) / "datafiles/studiolights/world/studio.exr"))
    env.image.pack()  # Así el .blend se puede mover de carpeta.
    bg = nodes["Background"]
    bg.inputs["Strength"].default_value = 0.8
    links.new(env.outputs["Color"], bg.inputs["Color"])
    for name, at, size, power in (("LGT_Key", (-2.6, 2.8, 4.2), (2.6, 2.6), 120), ("LGT_Strip", (3.4, 0.6, 2.6), (0.7, 3.6), 85), ("LGT_Rim", (0.4, -3.6, 1.8), (3.2, 0.5), 45), ("LGT_Fill", (0.3, 0.9, 9.0), (5.4, 5.4), 95), ("LGT_Side", (5.2, -0.6, 4.6), (4.0, 5.0), 130)):
        light = bpy.data.lights.new(name, "AREA")
        light.shape, light.size, light.size_y, light.energy = "RECTANGLE", *size, power
        obj = bpy.data.objects.new(name, light)
        obj.location = at
        obj.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(obj)


# Cada vista gira la medalla y deja quietas las luces, como al moverla en la mano.
VIEWS = {
    "front": (0, 0, 8.0, (0, 0)),
    "left": (-34, -14, 8.0, (0, 0)),
    "right": (30, 16, 8.0, (0, 0)),
    "edge": (-72, -8, 8.0, (0, 0)),
    "back": (180, 0, 8.0, (0, 0)),
    "macro": (-16, -10, 3.4, (-0.30, 0.02)),
    "bar": (-14, -8, 3.6, (0.10, 0.40)),
    "grip": (-6, -6, 2.6, (0.10, 0.24)),
    "top": (-6, 10, 2.6, (0.25, 0.80)),
    "rim": (-22, 24, 3.2, (0.0, -0.72)),
}


def main():
    args = arguments()
    out = Path(args.out)
    slug = unicodedata.normalize("NFD", FINISHES[args.rank].label.lower()).encode("ascii", "ignore").decode()
    name_out = args.name or f"medalla-{slug}-pecho"
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_homefile(use_empty=True, use_factory_startup=True)
    scene = bpy.context.scene
    obj = medal(args.pieces, FINISHES[args.rank])
    studio(scene)

    cam = bpy.data.objects.new("CAM_Review", bpy.data.cameras.new("CAM_Review"))
    cam.data.lens = 120
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "METAL"
    prefs.get_devices()
    for d in prefs.devices:
        d.use = d.type == "METAL"
    scene.cycles.device = "GPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = args.size
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Khronos PBR Neutral"

    for name in filter(None, args.views.split(",")):
        spin, tilt, far, (x, y) = VIEWS[name]
        obj.rotation_euler = (math.radians(tilt), math.radians(spin), 0)
        cam.location = (x, y, far)
        scene.render.filepath = str(out / f"{name}.png")
        bpy.ops.render.render(write_still=True)

    obj.rotation_euler = (0, 0, 0)
    cam.location = (0, 0, 8.0)
    if args.export:
        if not args.name:  # En la producción completa basta el .glb; el .blend se rehace cuando haga falta.
            bpy.ops.wm.save_as_mainfile(filepath=str(out / f"{name_out}.blend"), compress=True)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(out / f"{name_out}.glb"), use_selection=True, export_yup=True, export_image_format="AUTO", export_vertex_color="MATERIAL")


main()
