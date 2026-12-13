"""시연용 그림 만들기: data/db_seed.json 의 사진 주소를 저장소 안 SVG 그림으로 바꿉니다.
- 예전 주소(https://picsum.photos/seed/이름/폭/높이)를 찾아 assets/images/art/이름.svg 를 만들고,
  시드의 주소를 ../assets/images/art/이름.svg 로 바꿉니다 (site/ 화면 기준 경로).
- 같은 이름이면 언제나 같은 그림이 나옵니다. 인터넷 없이도 보입니다.
사용: python tools/make_art.py  →  그다음 python tools/build_data.py
"""
import json, pathlib, random, re

root = pathlib.Path(__file__).resolve().parent.parent
seed_path = root / "data" / "db_seed.json"
out = root / "assets" / "images" / "art"
out.mkdir(parents=True, exist_ok=True)

# 그림 전용 색 (BI 색 + 일러스트 보조색 Teal + 종이·먹 계열). 화면 글자·버튼 색이 아니라 그림 안에서만 씁니다.
PAPER = ["#F9F6F1", "#F1EDE6", "#E9E4DA", "#F3E7D3", "#E6EEF0", "#EFE6E9"]
INK = ["#1A283C", "#246B4B", "#FF5A36", "#FFB31A", "#4BA294", "#C9B79C", "#8C6A5A", "#5E6877", "#2E4A6B", "#D8865A"]

def art(name, w, h):
    r = random.Random(name)
    bg = r.choice(PAPER)
    cols = r.sample(INK, 4)
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" preserveAspectRatio="xMidYMid slice">',
         f'<rect width="{w}" height="{h}" fill="{bg}"/>']
    # 큰 면
    x, y = r.uniform(.1, .9) * w, r.uniform(.1, .9) * h
    s.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r.uniform(.25,.45)*min(w,h):.0f}" fill="{cols[0]}" opacity="{r.uniform(.75,.95):.2f}"/>')
    rw, rh = r.uniform(.25, .5) * w, r.uniform(.25, .5) * h
    s.append(f'<rect x="{r.uniform(0,w-rw):.0f}" y="{r.uniform(0,h-rh):.0f}" width="{rw:.0f}" height="{rh:.0f}" fill="{cols[1]}" opacity="{r.uniform(.7,.9):.2f}" transform="rotate({r.uniform(-12,12):.1f} {w/2:.0f} {h/2:.0f})"/>')
    # 선 두 줄
    for c in cols[2:]:
        pts = [(r.uniform(-.1, 1.1) * w, r.uniform(-.1, 1.1) * h) for _ in range(4)]
        d = f"M{pts[0][0]:.0f} {pts[0][1]:.0f} C{pts[1][0]:.0f} {pts[1][1]:.0f} {pts[2][0]:.0f} {pts[2][1]:.0f} {pts[3][0]:.0f} {pts[3][1]:.0f}"
        s.append(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{r.uniform(.015,.035)*min(w,h):.0f}" stroke-linecap="round"/>')
    # 작은 점
    s.append(f'<circle cx="{r.uniform(.1,.9)*w:.0f}" cy="{r.uniform(.1,.9)*h:.0f}" r="{r.uniform(.03,.07)*min(w,h):.0f}" fill="{cols[3]}"/>')
    s.append("</svg>\n")
    return "".join(s)

text = seed_path.read_text(encoding="utf-8")
pat = re.compile(r"https://picsum\.photos/seed/([A-Za-z0-9_-]+)/(\d+)/(\d+)")
made = set()
def repl(m):
    name, w, h = m.group(1), int(m.group(2)), int(m.group(3))
    if name not in made:
        (out / f"{name}.svg").write_text(art(name, w, h), encoding="utf-8")
        made.add(name)
    return f"../assets/images/art/{name}.svg"
text = pat.sub(repl, text)
seed_path.write_text(text, encoding="utf-8")
print(f"그림 {len(made)}개 만들고 시드 주소를 바꿨어요.")
