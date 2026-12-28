"""차 모형을 만드는 도구 모음(Blender 파이썬 모듈 bpy). 앞 = +Y, 위 = +Z, 단위 m.
LIGHT = True면 다른 차 29대에 쓸 가벼운 모형: 같은 모양을 적은 면으로 만든다."""
import math
from math import cos, pi, radians, sin

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

LIGHT = False


def reset(light):
    global LIGHT
    LIGHT = light
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def add(name, bm, mat, smooth=True, sub=0, bevel=0.0):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = smooth
    me.materials.append(material(mat))
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if bevel and not LIGHT:
        b = o.modifiers.new("bevel", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, 2, "ANGLE"
    if sub and not LIGHT:
        s = o.modifiers.new("sub", "SUBSURF")
        s.levels = s.render_levels = sub
    return o


def thin(items):
    """가벼운 모형에서는 단면을 한 칸 걸러 하나만 쓴다(양 끝은 남긴다)"""
    if not LIGHT or len(items) < 5:
        return items
    out = items[::2]
    return out if out[-1] is items[-1] else out + [items[-1]]


def loft(name, rings, mat, sub=1, cap=True, smooth=True):
    """단면 고리들을 이어 붙인 몸체"""
    rings = thin(rings)
    if LIGHT:
        rings = [r[::2] for r in rings]
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(rings[0])
    for a, b in zip(vs, vs[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    if cap:
        bm.faces.new(vs[0])
        bm.faces.new(vs[-1])
    return add(name, bm, mat, smooth=smooth, sub=sub)


def power(a, e):
    return math.copysign(abs(a) ** e, a)


def ring(axis, at, c, hu, hv, e=.6, n=12, shape=None):
    """모서리가 둥근 네모 단면. axis 방향으로 at 자리, 가운데 c, 반폭 hu·hv. e가 작을수록 네모에 가깝다"""
    out = []
    for i in range(n):
        t = 2 * pi * i / n
        u, v = power(cos(t), e) * hu, power(sin(t), e) * hv
        if shape:
            u, v = shape(u, v)
        out.append({"x": (at, c[0] + u, c[1] + v), "y": (c[0] + u, at, c[1] + v), "z": (c[0] + u, c[1] + v, at)}[axis])
    return out


def along_y(name, rows, mat, e=.6, n=16, sub=1, x=0.0, shape=None):
    """앞뒤로 긴 몸체. rows: (y, 반폭, 가운데 높이, 반높이)"""
    return loft(name, [ring("y", y, (x, zc), hw, hh, e, n, shape) for y, hw, zc, hh in rows], mat, sub)


def wing(name, y, z, span, chord, mat, tilt=0.0, thick=.10, bow=0.0, n=9):
    """좌우로 긴 날개"""
    rows = []
    for i in range(n):
        u = -1 + 2 * i / (n - 1)
        r = []
        for k in range(10):
            t = 2 * pi * k / 10
            p, q = cos(t) * chord / 2, sin(t) * chord * thick * (.55 + .45 * cos(t)) + .012 * (1 - cos(t) ** 2)
            r.append((u * span / 2, y + p * cos(tilt) - q * sin(tilt) - bow * u * u, z + p * sin(tilt) + q * cos(tilt)))
        rows.append(r)
    return loft(name, rows, mat, 0)


def tube(name, pts, r, mat, loop=False, seg=2):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 0 if LIGHT else seg
    cu.resolution_u = (2 if loop else 1) if LIGHT else 5
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts):
        p.co = (*q, 1)
    sp.use_endpoint_u, sp.use_cyclic_u, sp.order_u = not loop, loop, 3
    cu.use_fill_caps = not LIGHT
    o = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(o)
    cu.materials.append(material(mat))
    return o


def lathe(name, prof, mat, xf, n=28):
    """X축을 돌려 깎은 모양. prof: (x, 반지름)"""
    if LIGHT:
        n = max(6, n * 4 // 9)
    bm = bmesh.new()
    rows = [[bm.verts.new(xf @ Vector((x, r * cos(2 * pi * k / n), r * sin(2 * pi * k / n)))) for x, r in prof] for k in range(n)]
    for k in range(n):
        a, b = rows[k], rows[(k + 1) % n]
        for i in range(len(prof) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    return add(name, bm, mat)


def box(name, c, s, mat, rot=(0, 0, 0), bevel=.006):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    xf = Matrix.Translation(c) @ Euler([radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal((*s, 1))
    bmesh.ops.transform(bm, matrix=xf, verts=bm.verts)
    return add(name, bm, mat, smooth=False, bevel=bevel)


def plate(name, pts, axis, at, thick, mat, bevel=.004):
    """납작한 판. pts는 판 위의 (가로, 세로) 점들, axis는 두께 방향"""
    bm = bmesh.new()

    def v(p, d):
        return {"x": (at + d, p[0], p[1]), "z": (p[0], p[1], at + d)}[axis]
    a = [bm.verts.new(v(p, -thick / 2)) for p in pts]
    b = [bm.verts.new(v(p, thick / 2)) for p in pts]
    n = len(pts)
    bm.faces.new(a)
    bm.faces.new(b[::-1])
    for i in range(n):
        bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    return add(name, bm, mat, smooth=False, bevel=bevel)


def text(t, loc, rot, size, mat):
    cu = bpy.data.curves.new("num", "FONT")
    cu.body, cu.size, cu.extrude, cu.offset = t, size, .0015, .003
    cu.align_x, cu.align_y, cu.resolution_u = "CENTER", "CENTER", 1 if LIGHT else 3
    o = bpy.data.objects.new("num", cu)
    bpy.context.scene.collection.objects.link(o)
    cu.materials.append(material(mat))
    o.location, o.rotation_euler = loc, [radians(a) for a in rot]
    return o


def wheel(x, y, R, w, rim, spokes=0):
    """오른쪽 바퀴 하나(바깥쪽 = +X). 왼쪽은 게임에서 돌려 쓴다"""
    X = Matrix.Translation((x, y, R))
    h = w / 2
    out = [lathe("tyre", [(-h + .012, rim), (-h - .004, (R + rim) / 2), (-h + .006, R - .022), (-h + .028, R - .004), (0, R), (h - .028, R - .004), (h - .006, R - .022), (h + .004, (R + rim) / 2), (h, rim + .012), (h - .012, rim)] if not LIGHT else
                 [(-h, rim), (-h + .004, R - .018), (0, R), (h - .004, R - .018), (h, rim)], "rubber", X, 40)]
    if LIGHT:
        r = lathe("rim", [(-h + .01, rim), (-h + .05, .02), (h - .05, .02), (h - .02, rim)], "alu", X, 23)
        r.data.materials.append(material("dark"))
        for f in r.data.polygons:   # 바큇살 사이는 어둡게
            f.material_index = 1 if f.index % 3 == 0 or (f.index // 3) % 2 else 0
        return out + [r]
    out += [lathe("rim", [(-h + .012, rim + .002), (-h + .006, rim - .006), (-h + .03, rim - .014), (h - .05, rim - .016), (h - .012, rim - .008), (h - .004, rim - .002)], "alu", X, 32),
            lathe("inner", [(-h + .045, rim - .014), (-h + .05, .03), (-h + .05, .0005)], "dark", X, 20)]
    if spokes:
        out += [lathe("back", [(h - .10, rim - .012), (h - .11, .0005)], "dark", X, 24), lathe("hub", [(h - .08, .055), (h - .03, .045), (h - .02, .02), (h - .02, .0005)], "steel", X, 16)]
        for k in range(spokes):
            a = 2 * pi * k / spokes
            for d in (-.09, .09):
                out.append(tube("spoke", [X @ Vector((h - .055, .035 * cos(a), .035 * sin(a))), X @ Vector((h - .04, (rim - .008) * cos(a + d), (rim - .008) * sin(a + d)))], .010, "alu", seg=1))
    else:
        out.append(lathe("hub", [(h - .05, rim - .014), (h - .055, .045), (h - .03, .040), (h - .022, .022), (h - .022, .0005)], "alu", X, 20))
        for k in range(5):
            a = 2 * pi * k / 5
            out.append(lathe("bolt", [(h - .052, .008), (h - .026, .008), (h - .024, .0005)], "steel", X @ Matrix.Translation((0, .032 * cos(a), .032 * sin(a))), 6))
    return out


def cut(o, cutter):
    """o에서 cutter 모양을 파낸다(파낸 면은 cutter의 재질)"""
    m = o.modifiers.new("cut", "BOOLEAN")
    m.object, m.operation, m.solver, m.material_mode = cutter, "DIFFERENCE", "EXACT", "TRANSFER"
    cutter.hide_render = True
    return o


def capsule(bm, a, b, ra, rb, n=14, sq=(1, 1)):
    """몸을 만드는 캡슐"""
    a, b = Vector(a), Vector(b)
    d = b - a
    ln = d.length
    xf = Matrix.Translation(a) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    prof = [(-ra * cos(t), ra * sin(t)) for t in (.15, .5, .9, 1.3)] + [(ln * k / 4, ra + (rb - ra) * k / 4) for k in range(5)] + [(ln + rb * sin(t), rb * cos(t)) for t in (.3, .7, 1.1, 1.42)]
    rows = [[bm.verts.new(xf @ Vector((r * cos(2 * pi * i / n) * sq[0], r * sin(2 * pi * i / n) * sq[1], z))) for i in range(n)] for z, r in prof]
    for x, y in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((x[i], x[(i + 1) % n], y[(i + 1) % n], y[i]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])


def flesh(name, caps, mat, voxel=.011, smooth=6, faces=9000, light_faces=700):
    """캡슐들을 한 덩어리로 이어 붙이고 매끈하게 다듬은 몸"""
    bm = bmesh.new()
    for c in caps:
        capsule(bm, *c)
    o = add(name, bm, mat)
    r = o.modifiers.new("remesh", "REMESH")
    r.mode, r.voxel_size, r.use_smooth_shade = "VOXEL", voxel, True
    s = o.modifiers.new("smooth", "SMOOTH")
    s.iterations, s.factor = smooth, .5
    dg = bpy.context.evaluated_depsgraph_get()
    n = len(o.evaluated_get(dg).data.polygons) * 2
    d = o.modifiers.new("decimate", "DECIMATE")
    d.ratio = min(1.0, (light_faces if LIGHT else faces) / n)
    return o


def join(objs, name):
    """모두 합쳐 삼각형 하나의 메시로"""
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in objs:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
        me.transform(o.matrix_world)
        n = bpy.data.objects.new(o.name, me)
        bpy.context.scene.collection.objects.link(n)
        out.append(n)
    for o in objs:
        bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="DESELECT")
    for n in out:
        n.select_set(True)
    bpy.context.view_layer.objects.active = out[0]
    if len(out) > 1:
        bpy.ops.object.join()
    j = bpy.context.view_layer.objects.active
    j.name = j.data.name = name
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.object.mode_set(mode="OBJECT")
    return j
