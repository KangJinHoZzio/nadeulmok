#!/usr/bin/env python3
"""나들목 사이트 QR을 가운데 심벌을 넣어 만든다 (오류 복원 H, 심벌 뒤 흰 여백).
사용: python3 tools/make_qr.py 출력.svg [모듈색] [--bare]
--bare 를 주면 xmlns·크기 없이 발표자료 안에 넣을 <svg> 조각만 낸다.
"""
import re, sys
import segno

URL = "https://kangjinhozzio.github.io/nadeulmok/"
QUIET = 4

# 나들목 심벌(img/logo-mark.svg)의 네 획. 원래 좌표계 65.5 35.5 129 129
LOGO = [("M 121.51 57.57 L 114.44 50.50 A 24 24 0 0 0 80.50 84.44 L 121.51 125.46", "#FF5A36"),
        ("M 138.49 142.43 L 145.56 149.50 A 24 24 0 0 0 179.50 115.56 L 138.49 74.54", "#1A283C"),
        ("M 104.54 91.51 L 145.56 50.50 A 24 24 0 0 1 179.50 84.44 L 172.43 91.51", "#246B4B"),
        ("M 155.46 108.49 L 114.44 149.50 A 24 24 0 0 1 80.50 115.56 L 87.57 108.49", "#FFB31A")]

def build(color="#1A283C", bare=False, box_ratio=0.30):
    q = segno.make(URL, error="h", boost_error=False)
    m = [list(r) for r in q.matrix]
    n = len(m)
    # 가운데 흰 상자(모듈 칸에 맞춤, 홀수 칸)
    b = int(round(n * box_ratio)) | 1
    s = (n - b) // 2
    # 상자에 가려지는 모듈은 그리지 않는다
    d = []
    for y in range(n):
        x = 0
        while x < n:
            if m[y][x] and not (s <= x < s + b and s <= y < s + b):
                x0 = x
                while x < n and m[y][x] and not (s <= x < s + b and s <= y < s + b):
                    x += 1
                d.append(f"M{x0} {y}h{x-x0}v1h-{x-x0}z")
            else:
                x += 1
    span = n + 2 * QUIET
    pad = 0.9  # 심벌과 흰 상자 사이 여백(모듈)
    inner = b - 2 * pad
    k = inner / 129
    tx = s + pad - 65.5 * k
    ty = s + pad - 35.5 * k
    sw = 16  # 획 두께(원래 좌표)
    logo = "".join(f'<path d="{p}" stroke="{c}" stroke-width="{sw}" fill="none"/>' for p, c in LOGO)
    head = (f'<svg class="qr" viewBox="-{QUIET} -{QUIET} {span} {span}" role="img" '
            f'aria-label="나들목 사이트 QR 코드" shape-rendering="crispEdges">') if bare else (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{span*10}" height="{span*10}" '
            f'viewBox="-{QUIET} -{QUIET} {span} {span}" role="img" aria-label="나들목 사이트 QR 코드" shape-rendering="crispEdges">')
    svg = (head +
           f'<rect x="-{QUIET}" y="-{QUIET}" width="{span}" height="{span}" fill="#fff"/>'
           f'<path fill="{color}" d="{"".join(d)}"/>'
           f'<rect x="{s}" y="{s}" width="{b}" height="{b}" rx="1.2" fill="#fff"/>'
           f'<g transform="translate({tx:.3f} {ty:.3f}) scale({k:.5f})" shape-rendering="geometricPrecision">{logo}</g>'
           '</svg>')
    return svg, q.version, n, b

if __name__ == "__main__":
    out = sys.argv[1]
    color = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else "#1A283C"
    svg, v, n, b = build(color, bare="--bare" in sys.argv)
    open(out, "w", encoding="utf-8").write(svg if "--bare" in sys.argv else '<?xml version="1.0" encoding="utf-8"?>\n' + svg + "\n")
    print(f"version {v}, {n}x{n} modules, logo box {b}x{b} ({b*b/(n*n):.1%}) -> {out}")
