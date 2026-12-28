"""차와 운전자의 재질. 흠집·먼지·그늘을 무늬로 만들고 bake.py가 그림으로 굽는다.
고르는 색(차 색, 헬멧 색)은 굽지 않고 '색이 들어갈 만큼'(tint)만 따로 구워 게임에서 입힌다:
최종 색 = 나머지 색(rest) + 고른 색 × tint"""
import bpy

#        색(선형), 거칠기, 금속, 긁힘, 무늬, 고른 색을 입힐지
SPEC = {
    "paint": ((1, 1, 1), .24, 0, .6, "paint", True), "white": ((.75, .74, .71), .35, 0, .5, None, False), "rubber": ((.018, .018, .019), .82, 0, .3, "rubber", False),
    "alu": ((.62, .62, .63), .34, 1, .4, None, False), "steel": ((.42, .42, .44), .30, 1, .4, None, False), "dark": ((.016, .016, .018), .5, 0, .3, None, False),
    "floor": ((.018, .018, .019), .85, 0, .2, None, False),
    "carbon": ((.02, .02, .022), .36, 0, .3, "weave", False), "gold": ((.65, .38, .09), .35, 1, .3, None, False), "red": ((.5, .02, .02), .4, .6, .4, None, False),
    "burnt": ((.36, .24, .15), .42, 1, .5, None, False), "grille": ((.05, .05, .055), .55, .8, .2, "grille", False), "plastic": ((.55, .50, .40), .45, 0, .4, None, False),
    "suit": ((.62, .62, .62), .86, 0, 0, "suit", True), "glove": ((.03, .03, .032), .75, 0, 0, "cloth", False), "shoe": ((.045, .045, .05), .65, 0, 0, "cloth", False),
    "helmet": ((.95, .95, .95), .16, 0, .25, "helmet", True), "visor": ((.012, .014, .02), .06, 0, 0, None, False),
    "glow": ((.10, .85, 1.0), .4, 0, 0, None, False), "lamp": ((1.0, .03, .02), .4, 0, 0, None, False),
}


class Look:
    """재질 하나의 노드를 짓는 도우미"""

    def __init__(self, mat):
        mat.use_nodes = True
        self.nt = mat.node_tree
        self.nt.nodes.clear()

    def node(self, t, **k):
        n = self.nt.nodes.new(t)
        for a, b in k.items():
            setattr(n, a, b)
        return n

    def put(self, v, sock):
        if isinstance(v, (int, float)):
            sock.default_value = v
        elif isinstance(v, tuple):
            sock.default_value = (*v, 1)
        else:
            self.nt.links.new(v, sock)

    def calc(self, op, a, b=0.0):
        n = self.node("ShaderNodeMath", operation=op)
        self.put(a, n.inputs[0])
        self.put(b, n.inputs[1])
        return n.outputs[0]

    def mul(self, *v):
        out = v[0]
        for x in v[1:]:
            out = self.calc("MULTIPLY", out, x)
        return out

    def inv(self, v):
        return self.calc("SUBTRACT", 1.0, v)

    def mix(self, f, a, b):
        n = self.node("ShaderNodeMix", data_type="RGBA")
        self.put(f, n.inputs[0])
        self.put(a, n.inputs[6])
        self.put(b, n.inputs[7])
        return n.outputs[2]

    def noise(self, vec, scale, detail=4, rough=.55):
        n = self.node("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value, n.inputs["Detail"].default_value, n.inputs["Roughness"].default_value = scale, detail, rough
        self.nt.links.new(vec, n.inputs["Vector"])
        return n.outputs[0]

    def step(self, v, a, b):
        n = self.node("ShaderNodeMapRange")
        n.interpolation_type = "SMOOTHSTEP"
        self.nt.links.new(v, n.inputs[0])
        n.inputs[1].default_value, n.inputs[2].default_value = a, b
        return n.outputs[0]

    def band(self, v, a, b, soft=.002):
        return self.mul(self.step(v, a, a + soft), self.inv(self.step(v, b, b + soft)))

    def stretch(self, vec, scale, rot=(0, 0, 0)):
        n = self.node("ShaderNodeMapping")
        n.inputs["Scale"].default_value, n.inputs["Rotation"].default_value = scale, rot
        self.nt.links.new(vec, n.inputs[0])
        return n.outputs[0]


def build(mat, kind):
    color, rough, metal, wear, pattern, tinted = SPEC[mat.name]
    L = Look(mat)
    g = L.node("ShaderNodeNewGeometry")
    pos = g.outputs["Position"]
    xyz = L.node("ShaderNodeSeparateXYZ")
    L.put(pos, xyz.inputs[0])
    X, Y, Z = xyz.outputs
    up = L.node("ShaderNodeSeparateXYZ")
    L.put(g.outputs["Normal"], up.inputs[0])
    ax = L.calc("ABSOLUTE", X)
    # tint: 고른 색이 들어갈 만큼, rest: 나머지 색
    st = {"tint": float(color[0]) if tinted else 0.0, "rest": (0.0, 0.0, 0.0) if tinted else color}

    def over(f, c):
        st["tint"] = L.mul(st["tint"], L.inv(f)) if tinted else 0.0
        st["rest"] = L.mix(f, st["rest"], c)
    r, h, hs = rough, L.mul(L.noise(pos, 60, 3), .15), .0006
    white, navy, black = (.75, .74, .71), (.02, .03, .07), (.02, .02, .022)
    if pattern == "paint" and kind == "kart":
        d = L.calc("ADD", Y, L.mul(Z, .9))
        side = L.mul(L.step(ax, .44, .441), L.step(Y, -.30, -.299), L.inv(L.step(Y, .36, .361)))
        over(L.mul(side, L.calc("MAXIMUM", L.band(d, .06, .15), L.band(d, .18, .21))), white)
        front = L.step(Y, .40, .401)
        over(L.mul(front, L.inv(L.step(ax, .062, .064))), white)
        over(L.mul(front, L.band(ax, .072, .084)), navy)
    elif pattern == "paint" and kind == "formula":
        over(L.mul(L.inv(L.step(ax, .036, .037)), L.step(Z, .20, .21)), white)
        over(L.band(ax, .042, .048), navy)
        over(L.mul(L.step(ax, .28, .281), L.inv(L.step(ax, .60, .601)), L.band(L.calc("ADD", Z, L.mul(Y, .16)), .13, .185, .004)), navy)
        over(L.mul(L.step(ax, .28, .281), L.inv(L.step(ax, .60, .601)), L.band(L.calc("ADD", Z, L.mul(Y, .16)), .200, .212, .003)), white)
        over(L.mul(L.step(ax, .70, .701), L.band(Z, .06, .10)), white)
    elif pattern == "paint":
        d = L.calc("ADD", Z, L.mul(Y, -.10))
        over(L.mul(L.inv(L.step(ax, .44, .441)), L.band(L.calc("ADD", ax, L.mul(Y, .045)), .115, .155)), white)
        over(L.mul(L.inv(L.step(ax, .44, .441)), L.band(L.calc("ADD", ax, L.mul(Y, .045)), .165, .174)), navy)
        over(L.mul(L.step(ax, .46, .461), L.inv(L.step(d, .15, .155))), black)
        # 판과 판 사이의 이음매
        for y in (.62, -.60, -1.20):
            over(L.mul(L.band(Y, y, y + .005, .001), L.inv(L.step(ax, .44, .441))), (.01, .01, .01))
    elif pattern == "suit":
        over(L.calc("MAXIMUM", L.step(Z, .635, .645), L.mul(L.band(ax, .118, .142, .004), L.step(Z, .28, .285))), (.70, .69, .66))
        over(L.band(Z, .612, .628, .004), black)
        over(L.mul(L.band(Z, .375, .418, .003), L.step(L.mul(Y, -1.0), .2, .21)), black)
        fold = L.noise(L.stretch(pos, (1, 1, 2.6)), 9, 2, .4)
        h, hs = L.calc("ADD", fold, L.mul(L.noise(pos, 420, 1), .035)), .035
        over(L.mul(L.step(fold, .62, .32), .35), (.010, .010, .014))
    elif pattern == "cloth":
        h, hs = L.calc("ADD", L.noise(pos, 24, 2), L.mul(L.noise(pos, 500, 1), .06)), .012
    elif pattern == "rubber":
        h, hs = L.calc("ADD", L.noise(pos, 90, 6), L.mul(L.noise(pos, 24, 3), .5)), .005
        over(L.mul(L.step(L.noise(pos, 7, 5), .45, .75), .8), (.055, .050, .044))
    elif pattern == "weave":
        w = L.node("ShaderNodeTexChecker")
        w.inputs["Scale"].default_value = 130
        L.put(pos, w.inputs["Vector"])
        over(w.outputs[1], (.036, .036, .040))
        r = L.calc("ADD", L.mul(w.outputs[1], .12), .28)
    elif pattern == "grille":
        w = L.node("ShaderNodeTexWave", bands_direction="Z")
        w.inputs["Scale"].default_value = 60
        L.put(pos, w.inputs["Vector"])
        over(w.outputs[1], (.42, .42, .43))
        h, hs = w.outputs[1], .003
    elif pattern == "helmet":
        d = L.calc("ADD", L.calc("SUBTRACT", Z, .868), L.mul(L.calc("ADD", Y, .345), .35))
        over(L.band(d, .042, .074), white)
        over(L.band(d, .046, .070), black)
        over(L.band(d, .054, .062), white)
        over(L.step(d, -.062, -.066), black)
    if wear:
        # 아주 가는 긁힘
        line = L.step(L.noise(L.stretch(pos, (1, .06, 1), (.4, .3, .5)), 260, 2), .70, .74)
        line = L.mul(line, L.step(L.noise(pos, 5, 3), .48, .62), wear)
        over(L.mul(line, .55), (.45, .44, .42) if metal < .5 else (.75, .75, .75))
        r = L.calc("ADD", r, L.calc("ADD", L.mul(line, .3), L.mul(L.step(L.noise(pos, 14, 6), .4, .7), .16)))
        h = L.calc("SUBTRACT", h, L.mul(line, .5))
    dust = 0.0
    if mat.name not in ("glow", "lamp"):
        # 아래쪽일수록, 위를 보는 면일수록 먼지. 틈새는 그늘
        shiny = mat.name in ("paint", "white")
        low = L.mul(L.step(Z, .22 if shiny else .34, .03), L.step(L.noise(pos, 23 if shiny else 11, 7, .65), .40, .75), .30 if shiny else .5)
        flat = L.mul(L.step(up.outputs[2], .2, 1.0), L.step(L.noise(pos, 19, 6), .5, .8), .04 if mat.name in ("helmet", "visor", "suit", "paint", "white") else .10 if mat.name in ("carbon", "alu") else .28)
        dust = L.calc("MAXIMUM", low, flat)
        over(dust, (.105, .082, .060))
        r = L.calc("MINIMUM", L.calc("ADD", L.mul(dust, .5), r), .95)
        ao = L.node("ShaderNodeAmbientOcclusion", samples=8)
        ao.inputs["Distance"].default_value = .12
        over(L.mul(L.step(ao.outputs[1], .75, .15), .75), (.008, .007, .007))
    round_ = L.node("ShaderNodeBevel", samples=6)
    round_.inputs[0].default_value = .004
    bump = L.node("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 1, hs
    L.put(h, bump.inputs["Height"])
    L.put(round_.outputs[0], bump.inputs["Normal"])
    b = L.node("ShaderNodeBsdfPrincipled")
    L.put(bump.outputs[0], b.inputs["Normal"])
    out = L.node("ShaderNodeOutputMaterial", name="Out")
    L.put(b.outputs[0], out.inputs[0])
    b.name = "Lit"
    m = L.mul(L.inv(dust), float(metal))
    # 구울 값마다 빛나는 재질 하나씩. r = 고른 색 자리(차 또는 헬멧), b = 금속(운전자는 옷 색 자리)
    pack = L.node("ShaderNodeCombineColor")
    suit = mat.name == "suit"
    L.put(0.0 if suit else st["tint"], pack.inputs[0])
    L.put(r, pack.inputs[1])
    L.put(st["tint"] if suit else (0.0 if kind == "driver" else m), pack.inputs[2])
    for key, v in (("rest", st["rest"]), ("pack", pack.outputs[0])):
        e = L.node("ShaderNodeEmission", name=key)
        L.put(v, e.inputs[0])
