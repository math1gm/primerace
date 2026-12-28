"""차 모형을 만들고 질감을 구워 assets/real/cars에 넣는다.
준비: Python 3.13에 `pip install bpy==5.3.1 pillow` (블렌더를 따로 깔지 않아도 된다)
쓰는 법: python tools/cars/bake.py kart|formula|future|driver [light]   (한 가지에 1분쯤)
나오는 것: 이름.glb(모양만), 이름_c.webp(색), 이름_p.webp(고른 색 자리·거칠기·금속), 이름_n.webp(요철)"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
import numpy as np
from math import pi, radians
from mathutils import Matrix
from PIL import Image

import look
import models
import parts

kind, light = sys.argv[1], len(sys.argv) > 2
OUT = os.path.join(HERE, "..", "..", "assets", "real", "cars")
TMP = os.environ.get("TMPDIR", "/tmp")
name = kind + ("_light" if light else "")
N = 512 if light else 1024
os.makedirs(OUT, exist_ok=True)

parts.reset(light)
groups = getattr(models, kind)()
helpers = groups.pop("_del", [])
objs = []
for part, items in groups.items():
    if kind == "driver":
        for o in items:
            # 정점 색: r = 몸을 기울일 때 따라가는 정도, g = 머리, b = 핸들을 잡은 손
            o["hand"] = o.name.split(".")[0] in ("glove", "wheelrim", "dash", "spoke")
    marks = {}
    if kind == "driver":
        singles = []
        for o in items:
            head, hand = float(o.get("head", 0)), float(o["hand"])
            col = o.name.startswith("column")
            j = parts.join([o], "x")
            a = j.data.color_attributes.new("w", "FLOAT_COLOR", "POINT")
            s = lambda v, p, q: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, (v - p) / (q - p))))
            for v, c in zip(j.data.vertices, a.data):
                x, y, z = v.co
                grip = hand or s(y, -.04, .06) * s(z, .42, .46)
                lean = head or s(z, .22, .60) * (1 - s(y, -.24, .05))
                c.color = (0, 0, 0, 1) if col or part == "legs" else (lean, head, grip, 1)
            singles.append(j)
        items = singles
    j = parts.join(items, part)
    objs.append(j)
for o in helpers:
    bpy.data.objects.remove(o)
count = {o.name: len(o.data.polygons) for o in objs}
# 한 그림에 펴기
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=radians(60), island_margin=.004 if light else .003)
bpy.ops.object.mode_set(mode="OBJECT")
for m in bpy.data.materials:
    if m.users:
        look.build(m, kind)

S = bpy.context.scene
S.render.engine, S.cycles.device = "CYCLES", "CPU"
S.render.threads_mode, S.render.threads = "FIXED", int(os.environ.get("THREADS", "1"))
S.render.bake.margin = 6
used = {m for o in objs for m in o.data.materials}


def target(im):
    for m in used:
        n = m.node_tree.nodes.get("Target") or m.node_tree.nodes.new("ShaderNodeTexImage")
        n.name, n.image = "Target", im
        m.node_tree.nodes.active = n


def bake(key, samples):
    im = bpy.data.images.new(key, N, N, float_buffer=True)
    im.colorspace_settings.name = "Non-Color"
    target(im)
    S.cycles.samples = samples
    for m in used:
        t = m.node_tree
        t.links.new(t.nodes["Lit" if key == "normal" else key].outputs[0], t.nodes["Out"].inputs[0])
    bpy.ops.object.bake(type="NORMAL" if key == "normal" else "EMIT", use_clear=True)
    a = np.empty(N * N * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(N, N, 4)[::-1, :, :3]


def save(a, key, size=N, q=90):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
    if size != N:
        im = im.resize((size, size), Image.LANCZOS)
    im.save(os.path.join(OUT, f"{name}_{key}.webp"), quality=q)


k = 6 if light else 12
rest = np.clip(bake("rest", k), 0, 1)
save(np.where(rest < .0031308, rest * 12.92, 1.055 * np.power(np.maximum(rest, 1e-6), 1 / 2.4) - .055), "c")
save(bake("pack", k), "p", N if light else 512)
save(bake("normal", k), "n", q=92)

# 바퀴는 중심을 원점으로, 전체는 게임 모형과 같은 방향(앞 = glTF +Z)으로
rig = models.RIG.get(kind)
for o in objs:
    if o.name in ("front", "back"):
        x, y, r = rig[o.name]
        o.data.transform(Matrix.Translation((-x, -y, -r)))
    o.data.transform(Matrix.Rotation(pi, 4, "Z"))
    o.data.materials.clear()
    for p in o.data.polygons:
        p.material_index = 0
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_format="GLB", export_materials="NONE", export_tangents=False,
                          export_vertex_color="ACTIVE" if kind == "driver" else "NONE", export_active_vertex_color_when_no_material=True)
print("BAKED", name, count)
