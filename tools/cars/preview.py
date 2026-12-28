"""모양만 빨리 보기(회색). 쓰는 법: python preview.py kart|formula|future [light]"""
import sys, math, os
sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector
import parts, models
kind = sys.argv[1]
parts.reset(len(sys.argv) > 2)
g = getattr(models, kind)()
dele = g.pop("_del", [])
d = models.driver()
tri = {}
objs = []
for n, o in list(g.items()):
    j = parts.join(o, n); tri[n] = len(j.data.polygons); objs.append(j)
for o in dele: bpy.data.objects.remove(o)
off = models.RIG[kind]["driver"]
for n, o in d.items():
    j = parts.join(o, n); tri[n] = len(j.data.polygons); j.location = (0, off[1], off[0])
    if n == "legs" and kind != "kart": j.hide_render = True
for j in objs[1:]:
    c = j.copy(); c.scale.x = -1; bpy.context.scene.collection.objects.link(c)
print("TRIS", kind, tri, "car", tri["chassis"] + 2 * tri["front"] + 2 * tri["back"] + tri["body"] + (tri["legs"] if kind == "kart" else 0))
C = {"paint": (.6, .03, .03), "white": (.8, .8, .8), "rubber": (.02, .02, .02), "alu": (.6, .6, .6), "steel": (.4, .4, .4), "dark": (.02, .02, .02), "carbon": (.03, .03, .035), "suit": (.05, .1, .4), "helmet": (.8, .8, .8), "visor": (.01, .01, .02), "glow": (.1, .9, 1), "lamp": (1, .05, .03)}
for m in bpy.data.materials:
    m.diffuse_color = (*C.get(m.name, (.3, .25, .2)), 1)
S = bpy.context.scene; S.render.engine = "CYCLES"; S.cycles.samples = 8; S.cycles.device = "CPU"; S.render.resolution_x, S.render.resolution_y = 560, 420
S.render.threads_mode = "FIXED"; S.render.threads = 2
for m in bpy.data.materials:
    m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs[0].default_value = m.diffuse_color; b.inputs["Roughness"].default_value = .4
S.world = bpy.data.worlds.new("w"); S.world.use_nodes = True; S.world.node_tree.nodes["Background"].inputs[0].default_value = (.6, .7, .8, 1)
bpy.ops.object.light_add(type="SUN", rotation=(.8, 0, -.7)); bpy.context.object.data.energy = 3
bpy.ops.mesh.primitive_plane_add(size=30)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam
for i, p in enumerate(((.6, -4.4, 1.9), (3.0, 3.2, 1.5), (-3.6, -1.9, 1.2))):
    p = Vector(p); cam.location = p; cam.rotation_euler = (Vector((0, 0, .4)) - p).to_track_quat("-Z", "Y").to_euler()
    S.render.filepath = f"/tmp/blend/out/p_{kind}{'_l' if parts.LIGHT else ''}_{i}.png"; bpy.ops.render.render(write_still=True)
