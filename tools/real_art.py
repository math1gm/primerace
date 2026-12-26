"""현실적인 디자인 시험판의 질감·잎·하늘 그림을 코드로 만든다(외부 에셋 없음).
쓰는 법: python3 tools/real_art.py  → assets/real/*.webp, *.png
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "real"
N = 512
rng = np.random.default_rng(5)
DUSK_SUN = (-16.0, -125.0)   # 노을 해의 방향(도). real.gd의 DUSK_SUN과 같아야 한다(tests가 비교)


def noise(n, lo, hi, slope=1.0, stretch=(1.0, 1.0)):
    """이어 붙는 잡음(주파수 lo~hi, 평균 0·표준편차 1)"""
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[0]
    fx = np.fft.fftfreq(n)[None, :] * n * stretch[1]
    r = np.hypot(fx, fy)
    amp = np.where((r >= lo) & (r <= hi), 1.0 / np.maximum(r, 1) ** slope, 0)
    a = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * amp).real
    return (a - a.mean()) / a.std()


def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    l = np.sqrt(dx * dx + dy * dy + 1)
    return np.stack([-dx / l, dy / l, 1 / l], -1) * 0.5 + 0.5


def save(name, a, q=88):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(OUT / name, quality=q)


def rgb(v, col):
    return v[..., None] * np.array(col)


def surfaces():
    # 아스팔트: 자갈 알갱이 + 넓은 얼룩 (밝기 0.5가 기본, 색은 셰이더에서 곱한다)
    grain = noise(N, 60, 256, 0.0)
    stone = np.clip(noise(N, 40, 130, 0.3) - 0.9, 0, 2)
    h = grain * 0.35 + stone
    v = 0.48 + 0.07 * grain + 0.16 * stone + 0.012 * noise(N, 2, 14, 1.0)
    save("asphalt.webp", rgb(v, [1, 1, 1]))
    save("asphalt_n.webp", normal(h, 0.55), 92)
    # 콘크리트: 고운 얼룩 + 기포 구멍
    pits = np.clip(noise(N, 30, 90, 0.2) - 2.0, 0, 1)
    v = 0.5 + 0.05 * noise(N, 2, 30, 1.1) + 0.02 * noise(N, 60, 256, 0.0) - 0.18 * pits
    save("concrete.webp", rgb(v, [1, 1, 1]))
    # 잔디: 짧은 풀잎을 수만 번 겹쳐 그림
    im = Image.new("RGB", (N * 2, N * 2), (34, 46, 16))
    d = ImageDraw.Draw(im)
    for i in range(52000):
        x, y = rng.uniform(0, N * 2, 2)
        a, l = rng.uniform(0, 2 * np.pi), rng.uniform(8, 22)
        t = i / 52000
        g = 0.35 + 0.65 * t * rng.uniform(0.6, 1.0)
        dry = rng.random() < 0.10
        c = np.array([168, 150, 84] if dry else [96 + rng.uniform(-16, 22), 124 + rng.uniform(-10, 12), 46]) * g
        for ox in (0, -N * 2, N * 2):
            for oy in (0, -N * 2, N * 2):
                if -30 < x + ox < N * 2 + 30 and -30 < y + oy < N * 2 + 30:
                    d.line([x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l], fill=tuple(int(k) for k in c), width=2)
    im = im.resize((N, N), Image.LANCZOS)
    im.save(OUT / "grass.webp", quality=86)
    # 나무껍질: 세로로 긴 골
    b = noise(256, 6, 110, 0.8, (0.22, 1.0))
    ridge = np.abs(b)
    v = np.clip(0.28 + 0.24 * ridge + 0.05 * noise(256, 30, 128, 0.2), 0, 1)
    save("bark.webp", rgb(v.T, [1.0, 0.82, 0.64]))


def leaf(d, x, y, a, l, w, c):
    ca, sa = np.cos(a), np.sin(a)
    pts = [(0, 0), (.3, .42), (.55, .5), (.8, .3), (1, 0), (.8, -.3), (.55, -.5), (.3, -.42)]
    d.polygon([(x + ca * p * l - sa * q * w, y + sa * p * l + ca * q * w) for p, q in pts], fill=c)
    d.line([x, y, x + ca * l * .9, y + sa * l * .9], fill=tuple(int(k * .75) for k in c[:3]) + (255,), width=2)


def bleed(im):
    """투명한 곳의 색을 잎 색으로 채워 멀리서 검은 테두리가 생기지 않게"""
    a = np.asarray(im).astype(float)
    m = a[..., 3:] / 255
    fill = (a[..., :3] * m).sum((0, 1)) / m.sum()
    out = np.concatenate([a[..., :3] * m + fill * (1 - m), a[..., 3:]], -1)
    return Image.fromarray(out.astype(np.uint8))


def foliage():
    S = 1024
    # 넓은잎 가지 한 다발
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for k in range(16):
        a = rng.uniform(0, 2 * np.pi)
        d.line([S / 2, S / 2, S / 2 + np.cos(a) * 400, S / 2 + np.sin(a) * 400], fill=(74, 58, 40, 255), width=7)
    n = 1100
    for i in range(n):
        r = 430 * np.sqrt(rng.random())
        a = rng.uniform(0, 2 * np.pi)
        g = 0.5 + 0.5 * i / n
        c = np.array([92 + rng.uniform(-14, 26), 128 + rng.uniform(-14, 14), 44 + rng.uniform(-10, 10)]) * g
        leaf(d, S / 2 + np.cos(a) * r, S / 2 + np.sin(a) * r, a + rng.normal(0, .8), rng.uniform(38, 62), rng.uniform(20, 31), tuple(int(k) for k in c) + (255,))
    bleed(im.resize((512, 512), Image.LANCZOS)).save(OUT / "leaves.png")
    # 바늘잎 가지: 왼쪽 가운데가 줄기, 오른쪽이 끝
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def needles(x0, y0, x1, y1, ln, g0):
        L = np.hypot(x1 - x0, y1 - y0)
        ang = np.arctan2(y1 - y0, x1 - x0)
        d.line([x0, y0, x1, y1], fill=(70, 52, 36, 255), width=6)
        for t in np.arange(0, 1, 3.2 / L):
            for sgn in (-1, 1):
                a = ang + sgn * rng.uniform(.5, 1.0)
                l = ln * rng.uniform(.7, 1.1) * (1 - .45 * t)
                g = g0 * rng.uniform(.65, 1.1)
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                d.line([x, y, x + np.cos(a) * l, y + np.sin(a) * l], fill=(int(56 * g), int(88 * g), int(48 * g), 255), width=5)
    for t in np.linspace(.08, .9, 11):
        for sgn in (-1, 1):
            l = 430 * (1 - t) ** .75 + 50
            a = sgn * rng.uniform(.75, .95)
            x = t * S * .95
            needles(x, S / 2, min(x + np.cos(a) * l, S - 20), S / 2 + np.sin(a) * l, 62, .85 + .3 * t)
    needles(0, S / 2, S * .95, S / 2, 70, 1.15)
    bleed(im.resize((512, 512), Image.LANCZOS)).save(OUT / "needles.png")
    # 풀 포기: 아래에서 위로
    im = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(110):
        x = rng.uniform(70, 442)
        h, bend = rng.uniform(200, 480), rng.normal(0, 70)
        g = .55 + .5 * i / 110
        c = tuple(int(k * g) for k in ((150, 142, 78) if rng.random() < .12 else (98, 126, 48))) + (255,)
        ts = np.linspace(0, 1, 9)
        L = [(x + bend * t * t - 9 * (1 - t), 512 - h * t) for t in ts]
        R = [(x + bend * t * t + 9 * (1 - t), 512 - h * t) for t in ts[::-1]]
        d.polygon(L + R, fill=c)
    bleed(im.resize((256, 256), Image.LANCZOS)).save(OUT / "tuft.png")


def sky():
    """둥근 하늘 그림(가로 360°, 세로 180°). 구름과 옅은 먼 산. 해는 셰이더가 아니라 이 그림에 그린다."""
    W, H = 2048, 1024
    v = (np.arange(H) + .5) / H
    el = (0.5 - v) * np.pi
    up = np.clip(np.sin(el), 0, 1)[:, None, None]
    horizon, zen = np.array([.74, .82, .88]), np.array([.20, .40, .70])
    img = horizon + (zen - horizon) * (1 - np.exp(-up * 3.2))
    img = np.broadcast_to(img, (H, W, 3)).copy()
    # 구름: 머리 위 평평한 층을 원근으로 본 모양
    big = noise(1024, 3, 300, 1.55)
    az = (np.arange(W) + .5) / W * 2 * np.pi
    s = np.sin(np.maximum(el, .015))[:, None]
    dist = np.cos(el)[:, None] / (s + .10)
    px = ((np.sin(az)[None] * dist * 120) % 1024).astype(int)
    py = ((np.cos(az)[None] * dist * 120) % 1024).astype(int)
    c = big[py, px]
    dens = np.clip((c - .15) / 1.1, 0, 1)
    dens = dens * dens * (3 - 2 * dens)
    shade = big[(py + 14) % 1024, (px - 14) % 1024]
    lit = np.clip(.80 + .16 * (c - shade) * 2 + .1 * (1 - dens), .62, 1.0)[..., None] * np.array([1, .985, .96])
    fade = np.clip(np.degrees(el) / 9, 0, 1)[:, None]
    m = (dens * fade * .92)[..., None]
    img = img * (1 - m) + lit * m
    # 해(높이 55°, ShadowKit.SUN_ROTATION의 반대쪽)
    e, y = -0.9599311, -0.6108652
    sd = np.array([np.cos(e) * np.sin(y), -np.sin(e), np.cos(e) * np.cos(y)])
    # Godot 파노라마: u = atan2(x, -z)/2π (0~1)
    dirs = np.stack([np.sin(az)[None] * np.cos(el)[:, None], np.broadcast_to(np.sin(el)[:, None], (H, W)), -np.cos(az)[None] * np.cos(el)[:, None]], -1)
    ca = np.clip((dirs * sd).sum(-1), -1, 1)
    ang = np.degrees(np.arccos(ca))
    glow = (.55 * np.exp(-ang / 5) + .22 * np.exp(-ang / 22))[..., None]
    img = img + glow * np.array([1, .93, .78]) + (ang < 1.2)[..., None] * 1.0
    ridges = []
    # 먼 산 세 겹(멀수록 하늘색에 가깝게)
    for k, (top, amp, col, cut) in enumerate([(3.4, 1.9, [.62, .70, .78], 60), (2.1, 1.3, [.48, .57, .62], 120), (1.0, .7, [.34, .43, .40], 220)]):
        f = np.fft.rfftfreq(W) * W
        a = np.where((f >= 3) & (f <= cut), 1 / np.maximum(f, 1) ** 1.05, 0)
        r = np.fft.irfft(np.fft.rfft(rng.normal(size=W)) * a, W)
        r = top + amp * r / r.std()
        mask = np.clip((r[None] - np.degrees(el)[:, None]) / .18, 0, 1)[..., None]
        ridges.append(mask)
        base = np.array(col) + (horizon - np.array(col)) * np.clip(1 - np.degrees(el)[:, None, None] / 4, 0, 1) * .35
        img = img * (1 - mask) + base * mask
    below = (np.degrees(el) < -.3)[:, None, None]
    img = np.where(below, np.array([.33, .37, .24]), img)
    save("sky.webp", img, 90)
    dusk_sky(el, dirs, up, c - shade, dens, (dens * fade)[..., None], ridges, below)


def dusk_sky(el, dirs, up, relief, dens, cloud, ridges, below):
    """노을 하늘: 낮 하늘과 같은 구름·산에 해만 낮게(Real.DUSK_SUN과 같은 방향).
    해 쪽 지평선은 주황, 반대쪽은 옅은 분홍, 머리 위는 푸른 보라.
    화면의 톤 곡선(FILMIC)이 주황을 누렇게 밀어서 그림은 조금 더 붉게 그린다."""
    e, y = np.radians(DUSK_SUN)
    sd = np.array([np.cos(e) * np.sin(y), -np.sin(e), np.cos(e) * np.cos(y)])
    ang = np.degrees(np.arccos(np.clip((dirs * sd).sum(-1), -1, 1)))
    flat = np.hypot(dirs[..., 0], dirs[..., 2]) + 1e-6
    near = (dirs[..., 0] * sd[0] + dirs[..., 2] * sd[2]) / flat / np.hypot(sd[0], sd[2])
    near = ((near * .5 + .5) ** 2.2)[..., None]      # 1 = 해가 있는 쪽

    def mix(a, b, t):
        return np.array(a) * (1 - t) + np.array(b) * t

    low = mix([.84, .56, .58], [1.0, .52, .22], near)
    mid = mix([.58, .44, .62], [.94, .47, .38], near)
    img = mix(low, mid, 1 - np.exp(-up * 6.0))
    img = mix(img, [.25, .27, .55], 1 - np.exp(-np.maximum(up - .06, 0) * 2.6))
    lit = mix([.94, .60, .62], [1.0, .62, .38], near)
    dark = mix([.42, .37, .52], [.58, .38, .44], near)
    side = np.clip(.62 + .55 * relief - .25 * (dens - .5), 0, 1)[..., None]
    img = mix(img, mix(dark, lit, side), cloud * .88)
    glow = (.62 * np.exp(-ang / 4) + .34 * np.exp(-ang / 20))[..., None]
    img = img + glow * np.array([1, .58, .24]) + (ang < 1.5)[..., None] * 1.0
    for mask, far, col in zip(ridges, (.55, .35, .15), ([.50, .40, .52], [.38, .31, .44], [.27, .24, .32])):
        img = mix(img, mix(col, low, far * (.35 + .65 * near)), mask)
    save("sky_dusk.webp", np.where(below, np.array([.26, .23, .24]), img), 90)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    surfaces()
    foliage()
    sky()
    for p in sorted(OUT.glob("*.*")):
        if p.suffix in (".webp", ".png"):
            print(p.name, p.stat().st_size // 1024, "KB")
