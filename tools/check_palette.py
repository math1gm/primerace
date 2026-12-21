"""화면 캡처 색 검사: python3 tools/check_palette.py <png...>
팔레트 44색과 정확히 같은 픽셀, 그리고 3D 렌더러의 8비트 변환 오차(채널당 6 이하) 안에 드는 픽셀의 비율을 본다.
(Godot Compatibility 렌더러는 3D 색을 선형 8비트 버퍼를 거쳐 내보내서 어두운 색이 1~5 정도 어긋난다.)"""
import re, sys
from PIL import Image

src = open(__file__.replace("tools/check_palette.py", "scripts/pal.gd"), encoding="utf-8").read()
pal = [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in re.findall(r'"([0-9a-f]{6})"', src.split("const BG")[0])]
pal_set = set(pal)
fail = False
for path in sys.argv[1:]:
    im = Image.open(path).convert("RGB")
    counts = im.getcolors(1 << 20)
    total = sum(c for c, _ in counts)
    exact = near = 0
    for c, p in counts:
        if p in pal_set:
            exact += c
        elif min(max(abs(a - b) for a, b in zip(p, q)) for q in pal) <= 6:
            near += c
    off = total - exact - near
    print(f"{path}: 팔레트 그대로 {exact / total:.1%}, 변환 오차 안 {near / total:.1%}, 밖 {off / total:.2%}")
    if off / total > 0.01:
        fail = True
sys.exit(1 if fail else 0)
