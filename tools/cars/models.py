"""카트·포뮬러·미래형 차와 운전자 모형. 앞 = +Y, 위 = +Z, 단위 m(게임에서 RealCar가 크기를 맞춘다).
각 함수는 {부품 이름: [물체들]}을 돌려준다. 바퀴는 오른쪽 것만 만들고 왼쪽은 게임에서 돌려 쓴다."""
from math import acos, cos, degrees, pi, radians, sin

import bmesh
from mathutils import Matrix, Vector

import parts as P
from parts import along_y, box, cut, flesh, lathe, loft, plate, ring, text, tube, wheel, wing

SEAT = (0.0, -.33, .22)                                  # 몸을 기울이는 중심
STEER = Vector((0, .13, .50))                            # 핸들 가운데
STEER_AXIS = Vector((0, -.62, .78)).normalized()
HEAD = Vector((0, -.345, .868))
# 차마다: 앞바퀴·뒷바퀴 중심(오른쪽)과 반지름, 운전자를 옮길 거리(높이·앞뒤)
RIG = {
    "kart": {"front": (.56, .56, .130), "back": (.58, -.50, .140), "driver": (0, 0)},
    "formula": {"front": (.66, .90, .240), "back": (.64, -1.02, .260), "driver": (-.09, 0)},
    "future": {"front": (.64, .92, .240), "back": (.64, -.92, .260), "driver": (-.10, 0)},
}


def seat(y=0.0, z=0.0, mat="carbon"):
    bm = bmesh.new()
    rows, nj, ni = [], (4 if P.LIGHT else 8), (6 if P.LIGHT else 12)
    for j in range(nj + 1):
        t = j / nj
        w, dep = .200 + .012 * sin(pi * t), .32 * (1 - t) ** 1.3 + .13
        row = []
        for i in range(ni + 1):
            a = radians(-96 + 192 * i / ni)
            row.append(bm.verts.new((w * sin(a), y - .425 - .135 * t + dep * (1 - cos(a)) * .62, z + .085 + .56 * t - .05 * (abs(a) > 1.2) * t)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(ni):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    o = P.add("seat", bm, mat, sub=1)
    s = o.modifiers.new("shell", "SOLIDIFY")
    s.thickness, s.offset = .010, 0
    return o


def kart():
    full = not P.LIGHT
    k = []
    z = .075
    for s in (-1, 1):
        k += [tube("rail", [(s * .30, .92, z + .03), (s * .31, .70, z), (s * .27, .45, z), (s * .33, .1, z), (s * .33, -.3, z), (s * .31, -.55, z + .03), (s * .31, -.72, z + .05)], .016, "steel"),
              tube("stub", [(s * .30, .56, .10), (s * .42, .56, .13), (s * .52, .56, .13)], .017, "steel"),
              tube("seatstay", [(s * .19, -.45, .36), (s * .26, -.47, .24), (s * .31, -.50, .10)], .009, "steel")]
        if full:
            k += [tube("podbar", [(s * .33, .30, z), (s * .52, .30, z + .02), (s * .56, .12, z + .02), (s * .56, -.08, z + .02), (s * .50, -.2, z + .02), (s * .33, -.2, z)], .011, "steel"),
                  tube("tie", [(s * .05, .42, .16), (s * .42, .50, .13)], .007, "steel"),
                  tube("pedal", [(s * .13, .70, z), (s * .13, .74, .17), (s * .18, .74, .20)], .008, "steel")]
    for y, r in ((.92, .014), (.45, .015), (-.1, .015), (-.66, .015)):
        k.append(tube("cross", [(-.31, y, z + .01), (0, y, z), (.31, y, z + .01)], r, "steel"))
    k += [tube("axle", [(-.50, -.5, .14), (0, -.5, .14), (.50, -.5, .14)], .024, "steel"),
          box("floor", (0, .33, .056), (.56, 1.0, .006), "alu", bevel=.002)]
    if full:
        k += [lathe("disc", [(-.005, .02), (-.005, .095), (.005, .095), (.005, .02)], "steel", Matrix.Translation((-.2, -.5, .14)), 28),
              lathe("sprocket", [(-.004, .02), (-.004, .10), (.004, .10), (.004, .02)], "alu", Matrix.Translation((.24, -.5, .14)), 28),
              box("caliper", (-.2, -.41, .19), (.05, .07, .07), "gold")]
    # 앞 범퍼(앞으로 갈수록 낮은 쐐기)와 그 아래 검은 날
    k.append(loft("nose", [ring("x", .58 * (-1 + i / 6), (.88 - .20 * abs(-1 + i / 6) ** 2.4, .135 - .015 * abs(-1 + i / 6)), .180 - .060 * (-1 + i / 6) ** 2, .090 - .022 * abs(-1 + i / 6) ** 3, .5, 16,
                                lambda p, q: (p, q * (1 - .62 * max(0, p / .18)) - .035 * max(0, p / .18) if q > 0 else q * .8)) for i in range(13)], "paint"))
    if full:
        k.append(loft("lip", [ring("x", .60 * (-1 + i / 6), (.90 - .21 * abs(-1 + i / 6) ** 2.4, .058), .175 - .05 * (-1 + i / 6) ** 2, .008, .6, 10) for i in range(13)], "dark"))
    for s in (-1, 1):
        rows = []
        for i in range(9):
            t = i / 8
            e = min(1, 4 * min(t, 1 - t) + .35)
            rows.append(ring("y", .34 - .62 * t, (s * (.545 + .02 * t), .150 + .02 * t), .125 * e ** .5, .086 * e ** .6 * (1 + .15 * t), .45, 16,
                             lambda p, q, s=s: (p, q * (1 - .40 * (p * s > 0) * abs(p) / .125) if q > 0 else q * .75)))
        k.append(loft("pod", rows, "paint"))
    k.append(loft("panel", [ring("z", .26 + .30 * i / 6, (0, .56 - .17 * i / 6), .125 + .045 * sin(pi * min(1, i / 6 * 1.1)) - .05 * i / 6, .020 + .018 * sin(pi * i / 6), .8, 14, lambda p, q: (p, q - 1.6 * p * p)) for i in range(7)], "paint"))
    k.append(loft("rear", [ring("x", .66 * (-1 + i / 6), (-.80 + .10 * abs(-1 + i / 6) ** 3, .185), .055 - .015 * (-1 + i / 6) ** 4, .085 - .02 * (-1 + i / 6) ** 4, .45, 14) for i in range(13)], "paint"))
    k += [box("plate", (0, -.853, .185), (.52, .012, .105), "white", bevel=.005), text("17", (0, -.861, .183), (90, 0, 0), .10, "dark"), seat()]
    # 엔진(오른쪽)·라디에이터(왼쪽)·연료통·배기관
    k += [box("crank", (.40, -.24, .165), (.15, .19, .14), "alu", bevel=.02), box("head", (.40, -.19, .352), (.09, .09, .03), "red", (6, 0, 0), .008),
          box("airbox", (.37, -.44, .36), (.12, .17, .09), "dark", (0, 0, 8), .02), box("radiator", (-.42, -.16, .29), (.05, .22, .30), "alu", (0, 14, 0), .008),
          box("tank", (0, .33, .125), (.20, .24, .12), "plastic", bevel=.03),
          tube("pipe", [(.40, -.14, .25), (.42, -.06, .24), (.47, -.10, .25), (.47, -.34, .27), (.44, -.56, .29), (.30, -.66, .30)], .026, "burnt", seg=3),
          tube("muffler", [(.30, -.66, .30), (.16, -.67, .30), (.02, -.67, .30)], .048, "alu", seg=4)]
    if full:
        for i in range(6):
            k.append(box("fin", (.40, -.215 + .004 * i, .245 + .017 * i), (.135 - .004 * i, .135 - .004 * i, .007), "alu", (6, 0, 0), .001))
        k += [text("17", (0, .475, .41), (60, 0, 180), .12, "white"),
              lathe("clutch", [(-.03, .001), (-.03, .062), (.02, .066), (.03, .05), (.03, .001)], "steel", Matrix.Translation((.50, -.27, .165)), 24),
              tube("plug", [(.40, -.19, .36), (.40, -.18, .41), (.36, -.22, .42), (.32, -.30, .33)], .007, "dark"),
              lathe("carb", [(-.06, .001), (-.06, .040), (.06, .044), (.075, .03), (.075, .001)], "dark", Matrix.Translation((.33, -.40, .24)) @ Matrix.Rotation(pi / 2, 4, "Z"), 20),
              box("grille", (-.452, -.16, .298), (.006, .19, .26), "grille", (0, 14, 0), .001),
              tube("hose", [(-.40, -.07, .42), (-.2, .02, .30), (.1, 0, .2), (.32, -.14, .28)], .013, "dark")]
    else:
        k.append(box("fins", (.40, -.205, .29), (.12, .12, .10), "alu", (6, 0, 0)))
    f, b = RIG["kart"]["front"], RIG["kart"]["back"]
    return {"chassis": k, "front": wheel(f[0], f[1], f[2], .125, .066), "back": wheel(b[0], b[1], b[2], .205, .066)}


def cockpit(o, front, back, half, deep, rim):
    """몸체 o에 조종석 구멍을 판다"""
    n = 10 if P.LIGHT else 28
    pts = [(P.power(cos(2 * pi * i / n), .7) * half, (front + back) / 2 + P.power(sin(2 * pi * i / n), .7) * (front - back) / 2) for i in range(n)]
    c = plate("hole", pts, "z", rim, (rim - deep) * 2, "dark", 0)
    return cut(o, c), c


def arms(x, y, zlist, inner, mat="carbon"):
    """바퀴를 잡는 서스펜션 팔(좌우)"""
    out = []
    for s in (-1, 1):
        for z, dz in zlist:
            for dy in ((-.16, .14) if not P.LIGHT else (0,)):
                out.append(tube("arm", [(s * inner, y + dy, z + dz), (s * (inner + x) / 2, y + dy / 2, z + dz / 2), (s * x, y, z)], .011, mat))
    return out


def formula():
    full = not P.LIGHT
    k = []
    tub = along_y("tub", [(1.52, .045, .185, .030), (1.42, .070, .200, .048), (1.10, .115, .240, .080), (.70, .180, .285, .130), (.35, .250, .320, .175), (.05, .315, .335, .205),
                          (-.25, .340, .335, .212), (-.55, .315, .335, .215), (-.90, .200, .320, .185), (-1.20, .120, .300, .130), (-1.42, .075, .290, .080)], "paint", .62)
    tub, hole = cockpit(tub, .24, -.50, .205, .16, .48)
    k.append(tub)
    # 머리 뒤 공기 흡입구와 엔진 덮개
    k.append(along_y("cover", [(-.52, .070, .735, .080), (-.58, .098, .690, .135), (-.74, .105, .600, .205), (-.97, .085, .520, .185), (-1.18, .058, .440, .150), (-1.40, .030, .360, .090)], "paint", .75))
    k.append(box("intake", (0, -.517, .742), (.085, .014, .085), "dark", bevel=.02))
    k.append(plate("fin", [(-.80, .77), (-1.36, .62), (-1.36, .42), (-.80, .56)], "x", 0, .010, "paint"))
    for s in (-1, 1):
        k.append(loft("pod", [ring("y", y, (s * x, z), hw, hh, .5, 16) for y, x, hw, z, hh in ((.12, .42, .115, .265, .120), (.02, .43, .150, .270, .145), (-.30, .43, .150, .265, .145), (-.65, .37, .125, .245, .120), (-.98, .26, .080, .220, .085))], "paint"))
        k.append(box("inlet", (s * .43, .122, .270), (.175, .016, .165), "dark", bevel=.02))
        k.append(plate("endplate", [(1.16, .065), (1.58, .065), (1.60, .15), (1.42, .27), (1.18, .24)], "x", s * .735, .014, "paint"))
        k.append(plate("side", [(-1.24, .42), (-1.58, .42), (-1.60, .93), (-1.27, .93)], "x", s * .475, .014, "paint"))
        if full:
            k += [box("mirror", (s * .335, .20, .585), (.10, .035, .055), "paint", bevel=.015), tube("stay", [(s * .24, .17, .50), (s * .29, .19, .55)], .006, "carbon"),
                  tube("strut", [(s * .06, 1.42, .16), (s * .06, 1.40, .10)], .014, "carbon"),
                  box("vane", (s * .30, .48, .16), (.008, .26, .16), "carbon", (0, 0, 8 * s), .002)]
    # 바닥판과 뒤 날개, 앞 날개
    k.append(plate("floor", [(-.20, .72), (.20, .72), (.60, .18), (.63, -.55), (.42, -.86), (.42, -1.35), (-.42, -1.35), (-.42, -.86), (-.63, -.55), (-.60, .18)], "z", .072, .016, "floor", .003))
    k += [wing("front1", 1.43, .095, 1.46, .23, "paint", radians(-5), .10, .10), wing("front2", 1.27, .150, 1.44, .15, "carbon", radians(-22), .09, .08),
          wing("rear1", -1.40, .845, .95, .26, "carbon", radians(-9), .10), wing("rear2", -1.545, .900, .95, .12, "paint", radians(-32), .10),
          wing("beam", -1.42, .46, .94, .13, "carbon", radians(-8), .10),
          plate("pylon", [(-1.24, .38), (-1.40, .38), (-1.46, .84), (-1.34, .84)], "x", 0, .022, "carbon")]
    k.append(box("light", (0, -1.475, .300), (.075, .020, .105), "lamp", bevel=.006))
    k.append(box("gearbox", (0, -1.36, .235), (.17, .22, .17), "alu", bevel=.03))
    if full:
        for i in range(-2, 3):
            k.append(box("diffuser", (i * .17, -1.40, .135), (.008, .20, .12), "carbon", (-14, 0, 0), .002))
        k += [tube("exhaust", [(0, -1.10, .42), (0, -1.30, .41), (0, -1.45, .405)], .034, "burnt", seg=3),
              text("7", (0, 1.05, .327), (13, 0, 180), .15, "white")]
        for s in (-1, 1):
            k.append(text("7", (s * .486, -1.42, .66), (90, 0, 90 * s), .26, "white"))
            k.append(tube("driveshaft", [(s * .10, -1.02, .26), (s * .55, -1.02, .26)], .018, "steel"))
    # 머리 보호대(헤일로)
    k.append(tube("halo", [(-.215, -.44, .60), (-.235, -.20, .665), (-.165, .06, .69), (0, .15, .69), (.165, .06, .69), (.235, -.20, .665), (.215, -.44, .60)], .021, "dark", seg=3))
    k.append(tube("halopost", [(0, .15, .69), (0, .21, .62), (0, .27, .50)], .016, "dark", seg=3))
    f, b = RIG["formula"]["front"], RIG["formula"]["back"]
    k += arms(f[0] - .08, f[1], ((.33, .03), (.16, .02)), .13) + arms(b[0] - .10, b[1], ((.36, .02), (.17, .02)), .11)
    return {"chassis": k, "front": wheel(*f, .200, .150, 6), "back": wheel(*b, .270, .150, 6), "_del": [hole]}


def arch(x, y, z, r, half, a0, a1, mat="paint"):
    """바퀴 위를 덮는 둥근 덮개"""
    rows = []
    n = 12
    for i in range(n + 1):
        t = i / n
        a = radians(a0 + (a1 - a0) * t)
        e = .55 + .45 * min(1, 5 * min(t, 1 - t))
        # 덮개 단면: 바깥은 둥글고 안쪽은 납작
        row = []
        for q in range(12):
            b = 2 * pi * q / 12
            u, v = P.power(cos(b), .6) * half * e, P.power(sin(b), .8) * .030 * e
            v -= .22 * (u / half) ** 2 * half * .55
            row.append((x + u, y + (r + v) * cos(a), z + (r + v) * sin(a)))
        rows.append(row)
    return loft("arch", rows, mat)


def future():
    full = not P.LIGHT
    k = []
    f, b = RIG["future"]["front"], RIG["future"]["back"]
    body = along_y("body", [(1.50, .10, .150, .035), (1.38, .22, .175, .060), (1.10, .33, .215, .095), (.70, .37, .265, .140), (.32, .39, .320, .195), (0, .41, .345, .225),
                            (-.35, .43, .355, .240), (-.70, .42, .360, .235), (-1.05, .39, .365, .205), (-1.35, .36, .375, .150), (-1.48, .33, .380, .110)], "paint", .5, shape=lambda p, q: (p * (1 - .22 * max(0, q) / .2), q))
    body, hole = cockpit(body, .26, -.52, .220, .17, .50)
    k.append(body)
    for s in (-1, 1):
        k.append(arch(s * f[0], f[1], f[2], f[2] + .055, .125, -8, 176))
        k.append(arch(s * b[0], b[1], b[2], b[2] + .055, .165, 2, 190))
        k.append(loft("pod", [ring("y", y, (s * x, z), hw, hh, .45, 16) for y, x, hw, z, hh in ((.60, .50, .035, .20, .05), (.45, .53, .11, .215, .095), (.10, .545, .155, .235, .125), (-.30, .545, .165, .260, .150), (-.58, .53, .13, .275, .150), (-.66, .52, .09, .28, .12))], "paint"))
        k.append(box("strip", (s * .706, -.05, .205), (.010, .62, .020), "glow", bevel=.003))
        k.append(box("lamp", (s * .235, 1.385, .205), (.12, .02, .018), "glow", (0, 0, -16 * s), .003))
        k.append(plate("tailfin", [(-1.02, .46), (-1.52, .50), (-1.60, .80), (-1.36, .80)], "x", s * .50, .016, "paint"))
        k.append(tube("nozzle", [(s * .17, -1.30, .36), (s * .17, -1.52, .36)], .070, "burnt", seg=4))
        k.append(lathe("jet", [(0, .001), (0, .050)], "glow", Matrix.Translation((s * .17, -1.535, .36)) @ Matrix.Rotation(-pi / 2, 4, "Z"), 18))
        if full:
            k.append(text("23", (s * .713, -.30, .30), (90, 0, 90 * s), .14, "white"))
            k.append(tube("scoop", [(s * .30, -.62, .585), (s * .27, -.95, .575), (s * .22, -1.28, .52)], .035, "dark", seg=3))
    # 머리받이에서 뒤로 흐르는 지느러미, 뒤 날개, 조명 띠
    k.append(along_y("spine", [(-.50, .125, .640, .110), (-.58, .130, .650, .140), (-.85, .095, .610, .125), (-1.20, .055, .560, .090), (-1.46, .030, .510, .050)], "paint", .7))
    k += [wing("rear1", -1.48, .795, 1.04, .24, "carbon", radians(-10), .10, -.06), box("tail", (0, -1.500, .485), (.62, .016, .030), "lamp", bevel=.004),
          box("panel", (0, -1.488, .375), (.60, .020, .165), "dark", bevel=.01),
          plate("floor", [(-.30, 1.30), (.30, 1.30), (.40, .60), (.66, .50), (.66, -.60), (.44, -.70), (.44, -1.50), (-.44, -1.50), (-.44, -.70), (-.66, -.60), (-.66, .50), (-.40, .60)], "z", .075, .018, "floor", .003),
          wing("splitter", 1.42, .070, 1.30, .20, "carbon", 0, .08, .22)]
    for i in (-2, -1, 0, 1, 2) if full else (-1, 1):
        k.append(box("diffuser", (i * .15, -1.47, .165), (.010, .20, .17), "carbon", (-18, 0, 0), .002))
    # 낮은 바람막이
    bm = bmesh.new()
    n = 6 if P.LIGHT else 18
    lo = [bm.verts.new((.235 * sin(a), .16 + .135 * cos(a), .505)) for a in [radians(-105 + 210 * i / n) for i in range(n + 1)]]
    hi = [bm.verts.new((.195 * sin(a), .07 + .125 * cos(a), .505 + .125 * (.45 + .55 * max(0, cos(a))))) for a in [radians(-105 + 210 * i / n) for i in range(n + 1)]]
    for i in range(n):
        bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]))
    o = P.add("screen", bm, "visor")
    m = o.modifiers.new("shell", "SOLIDIFY")
    m.thickness = .006
    k.append(o)
    k += arms(f[0] - .10, f[1], ((.30, .0),), .30) + arms(b[0] - .12, b[1], ((.30, .0),), .34)
    return {"chassis": k, "front": wheel(*f, .190, .165, 5), "back": wheel(*b, .260, .175, 5), "_del": [hole]}


def driver():
    """몸통·팔·머리(차 세 종류가 함께 쓴다)와 다리(카트만). 손은 핸들을 잡고 있다."""
    full = not P.LIGHT
    top = [((0, -.30, .21), (0, -.37, .42), .135, .135, 16, (1.12, .82)), ((0, -.37, .42), (0, -.385, .60), .140, .150, 16, (1.18, .78)),
           ((-.10, -.385, .665), (.10, -.385, .665), .082, .082), ((0, -.38, .68), (0, -.36, .75), .068, .060)]
    legs = []
    for s in (-1, 1):
        top += [((s * .165, -.385, .655), (s * .255, -.20, .47), .068, .054), ((s * .255, -.20, .47), (s * .165, .045, .505), .053, .038)]
        legs += [((s * .09, -.28, .19), (s * .185, .16, .33), .092, .070), ((s * .185, .16, .33), (s * .155, .52, .15), .066, .046)]
    m = [flesh("suit", top, "suit", faces=5200, light_faces=520), flesh("collar", [((0, -.382, .690), (0, -.37, .728), .100, .088, 18, (1.1, 1.0))], "dark", .009, 4, 500, 60)]
    g = [flesh("legs", legs, "suit", faces=2600, light_faces=200)]
    for s in (-1, 1):
        m.append(flesh("glove", [((s * .166, .035, .505), (s * .146, .115, .515), .038, .042), ((s * .146, .105, .53), (s * .135, .15, .49), .034, .030), ((s * .14, .10, .53), (s * .105, .125, .525), .018, .016)], "glove", .007, 3, 500, 50))
        g.append(flesh("shoe", [((s * .155, .52, .145), (s * .155, .56, .135), .050, .047), ((s * .155, .55, .115), (s * .150, .67, .175), .043, .036)], "shoe", .008, 4, 400, 40))
    # 핸들(손과 함께 돌아간다)
    ax, C, U = STEER_AXIS, STEER, Vector((1, 0, 0))
    V = ax.cross(U)
    m.append(tube("wheelrim", [C + U * .145 * cos(2 * pi * q / 16) + V * (.125 * sin(2 * pi * q / 16) if sin(2 * pi * q / 16) > -.6 else -.078) for q in range(0, 16, 1 if full else 2)], .0145, "dark", True))
    m.append(box("dash", C + ax * .012, (.09, .062, .014), "dark", (degrees(acos(ax.z)), 0, 0)))
    m.append(tube("column", [C, C - ax * .2, C - ax * .47], .011, "steel"))
    if full:
        for q in (90, 210, 330):
            m.append(tube("spoke", [C, C + U * .14 * cos(radians(q)) + V * .12 * sin(radians(q))], .008, "alu"))

    # 헬멧
    def shell(u, v, k=1.0):
        th, ph = u * 2 * pi, v * pi
        x, y, z = sin(ph) * sin(th), sin(ph) * cos(th), cos(ph)
        w = .128 * (1 - .10 * max(0, -z))
        ln, top_ = (.162 if y > 0 else .150), (.142 if z > 0 else .135)
        return HEAD + Vector((x * w * k, y * ln * (1 + .16 * max(0, -z) * max(0, y)) * k + .012, max(z, -.86) * top_ * k))

    nu, nv = (48, 28) if full else (16, 10)

    def patch(inside, k=1.0):
        bm, seen = bmesh.new(), {}

        def vert(i, j):
            key = (i % nu, j)
            if key not in seen:
                seen[key] = bm.verts.new(shell((i % nu) / nu, .02 + .95 * j / nv, k))
            return seen[key]
        for i in range(nu):
            for j in range(nv):
                u, v = ((i + .5) / nu + .5) % 1 - .5, .02 + .95 * (j + .5) / nv
                if inside(u, v):
                    bm.faces.new((vert(i, j), vert(i, j + 1), vert(i + 1, j + 1), vert(i + 1, j)))
        return bm
    gap = lambda u, v: full and abs(u) < .235 and .40 - .02 * (abs(u) < .12) < v < .605
    h = [P.add("helmet", patch(lambda u, v: not gap(u, v)), "helmet"), P.add("visor", patch(lambda u, v: abs(u) < .255 and .385 < v < .62, 1.012), "visor")]
    if full:
        for o, t in zip(h, (.012, .003)):
            sh = o.modifiers.new("shell", "SOLIDIFY")
            sh.thickness, sh.offset = t, -1
        for s in (-1, 1):
            h.append(lathe("pivot", [(0, .024), (.008, .022), (.010, .0005)], "dark", Matrix.Translation(HEAD + Vector((s * .124, .015, .006))) @ Matrix.Diagonal((s, 1, 1, 1)), 18))
    h.append(loft("spoiler", [ring("x", .085 * u, (HEAD.y - .135 + .02 * u * u, HEAD.z + .085 - .012 * abs(u)), .034 * (1 - .35 * u * u), .007, .8, 10) for u in (-1, -.6, 0, .6, 1)], "dark"))
    for o in h:
        o["head"] = 1
    return {"body": m + h, "legs": g}
