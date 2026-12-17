#!/usr/bin/env python3
"""발표자료 index.html을 사진·폰트가 모두 들어간 파일 하나로 만든다.
휴대폰 리모컨 스크립트(vendor)도 넣는다. 영상(video/*.mp4)은 크기 때문에 넣지 않고, 결과 파일 옆 video 폴더를 그대로 쓴다.
사용: python3 tools/build_single.py [출력경로]  (docs/presentation 에서 실행)
"""
import base64, mimetypes, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "index.html"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "nadeulmok_presentation_final.html"

MIME = {".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".png": "image/png",
        ".svg": "image/svg+xml", ".woff2": "font/woff2", ".webp": "image/webp"}

def data_uri(rel):
    p = ROOT / rel
    mt = MIME.get(p.suffix.lower()) or mimetypes.guess_type(p.name)[0]
    return f"data:{mt};base64," + base64.b64encode(p.read_bytes()).decode()

html = SRC.read_text(encoding="utf-8")

# 1) 폰트: 두 경로 중 fonts/ 쪽만 남기고 data URI로
def font(m):
    return f'src:url({data_uri(m.group(1))}) format("woff2");'
html, nf = re.subn(r'src:url\((fonts/[^)]+\.woff2)\) format\("woff2"\),url\([^)]+\) format\("woff2"\);', font, html)

# 2) 갤러리 사진(img/g/${n}.jpg)은 JS가 만들므로 이름표를 넣고 그 표에서 꺼내게 바꾼다
gal = sorted((ROOT / "img/g").glob("*.jpg"))
table = "const G={" + ",".join(f'"{p.stem}":"{data_uri(p.relative_to(ROOT))}"' for p in gal) + "};"
html, ng = re.subn(r'src="img/g/\$\{n\}\.jpg"', 'src="${G[n]}"', html)
html = html.replace("const spaces=[];", table + "\n  const spaces=[];", 1)

# 3) 나머지 img/ 와 video 포스터(jpg)
cache = {}
def attr(m):
    rel = m.group(2)
    if rel not in cache:
        cache[rel] = data_uri(rel)
    return f'{m.group(1)}="{cache[rel]}"'
html, ni = re.subn(r'\b(src|poster)="((?:img|video)/[^"$]+\.(?:jpg|jpeg|png|svg|webp))"', attr, html)

# 남은 상대 경로 점검
left = re.findall(r'(?:src|poster|href)="(?!data:|https?:|#|\$\{G\[n\]\}|video/[^"]+\.mp4|vendor/[^"]+\.js)[^"]*"', html)
left += re.findall(r'url\((?!data:|#)[^)]*\)', html)
# 휴대폰 리모컨용 스크립트(vendor/*.js)도 파일 안에 넣는다(경로 점검 뒤에: 스크립트 속 문자열을 경로로 잘못 세지 않게)
def script(m):
    js = (ROOT / m.group(1)).read_text(encoding="utf-8")
    assert "</script" not in js.lower()
    return "<script>/* " + m.group(1) + " */\n" + js + "\n</script>"
html, nj = re.subn(r'<script src="(vendor/[^"]+\.js)"></script>', script, html)

OUT.write_text(html, encoding="utf-8")
print(f"fonts {nf}, gallery {len(gal)} (template {ng}), attrs {ni}, scripts {nj}, left {left}")
print(f"{OUT} {OUT.stat().st_size:,} bytes")
