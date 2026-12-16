"""시연용 그림 만들기: data/db_seed.json 의 사진 주소를 저장소 안 SVG 그림으로 바꾸고,
assets/images/art/ 의 그림을 나들목 컨셉(그림·작업실·팔레트)에 맞게 (다시) 그립니다.
- 예전 주소(https://picsum.photos/seed/이름/폭/높이)가 남아 있으면 찾아서
  assets/images/art/이름.svg 를 만들고, 시드의 주소를 ../assets/images/art/이름.svg 로 바꿉니다.
- 이미 만들어진 그림은 이름 앞머리(artist, studio, work, brand, vineyard, winery, card, drop)로
  종류를 가늠해 그에 맞는 장면으로 다시 그립니다. 폭·높이는 기존 파일 그대로 유지합니다.
- 같은 이름이면 언제나 같은 그림이 나옵니다. 인터넷 없이도 보입니다.
사용: python tools/make_art.py  →  (시드를 고쳤다면) python tools/build_data.py
"""
import glob, pathlib, random, re

root = pathlib.Path(__file__).resolve().parent.parent
seed_path = root / "data" / "db_seed.json"
out = root / "assets" / "images" / "art"
out.mkdir(parents=True, exist_ok=True)

# 그림 전용 색 (BI 색 + 일러스트 보조색). 화면 글자·버튼 색이 아니라 그림 안에서만 씁니다.
PAPER = ["#F9F6F1", "#F1EDE6", "#E9E4DA", "#F3E7D3", "#E6EEF0", "#EFE6E9"]
INK = ["#1A283C", "#246B4B", "#FF5A36", "#FFB31A", "#4BA294", "#C9B79C", "#8C6A5A", "#5E6877", "#2E4A6B", "#D8865A"]
BADGE = ["#FF5A36", "#246B4B", "#FFB31A", "#1A283C"]  # 배지 원 색 (BI 메인 색)

# 나들목 BI 확장 심볼의 "팔레트" 아이콘 (assets/images/hobby-symbol-on-navy.svg 에서 그대로 가져옴).
PALETTE_PATH = ("M12 2.5c5.5 0 9.5 3.8 9.5 8.3 0 3-2.4 4.2-4.6 4.2h-1.6c-1.2 0-1.9 1.2-1.3 2.2"
                ".7 1.3-.1 3.3-2.3 3.3C6.4 20.5 2.5 16.6 2.5 11.5S6.6 2.5 12 2.5z")
PALETTE_DABS = [(7.4, 11), (9.6, 6.8), (14.4, 6.4), (17.6, 9.8)]


def _stroke_path(r, w, h, color, weight=1.0, opacity=None):
    pts = [(r.uniform(-.1, 1.1) * w, r.uniform(-.1, 1.1) * h) for _ in range(4)]
    d = f"M{pts[0][0]:.0f} {pts[0][1]:.0f} C{pts[1][0]:.0f} {pts[1][1]:.0f} {pts[2][0]:.0f} {pts[2][1]:.0f} {pts[3][0]:.0f} {pts[3][1]:.0f}"
    sw = r.uniform(.012, .03) * min(w, h) * weight
    op = opacity if opacity is not None else r.uniform(.5, .85)
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{sw:.0f}" stroke-linecap="round" opacity="{op:.2f}"/>'


def _dots(r, n, w, h, color):
    return [f'<circle cx="{r.uniform(.05,.95)*w:.0f}" cy="{r.uniform(.05,.95)*h:.0f}" '
            f'r="{r.uniform(.004,.012)*min(w,h):.0f}" fill="{color}" opacity="{r.uniform(.25,.5):.2f}"/>'
            for _ in range(n)]


def _palette_badge(r, cx, cy, radius, ring_color, icon_color, dab_color):
    scale = (radius * 1.7) / 24
    dx, dy = cx - 12 * scale, cy - 12 * scale
    s = [f'<circle cx="{cx:.0f}" cy="{cy:.0f}" r="{radius:.0f}" fill="{ring_color}"/>',
         f'<g transform="translate({dx:.1f} {dy:.1f}) scale({scale:.3f})">',
         f'<path d="{PALETTE_PATH}" fill="{icon_color}"/>']
    for (px, py) in PALETTE_DABS:
        s.append(f'<circle cx="{px}" cy="{py}" r="1.7" fill="{dab_color}"/>')
    s.append('</g>')
    return s


def _painterly(r, w, h, bg, cols, n_strokes=3):
    """캔버스 위 추상 붓질: 큰 색 면 + 사각 붓자국 + 곡선 붓질 + 질감 점."""
    s = [f'<rect width="{w}" height="{h}" fill="{bg}"/>']
    cx, cy = r.uniform(.15, .85) * w, r.uniform(.15, .85) * h
    s.append(f'<circle cx="{cx:.0f}" cy="{cy:.0f}" r="{r.uniform(.22,.4)*min(w,h):.0f}" fill="{cols[0]}" opacity="{r.uniform(.7,.92):.2f}"/>')
    rw, rh = r.uniform(.25, .5) * w, r.uniform(.22, .45) * h
    s.append(f'<rect x="{r.uniform(0,w-rw):.0f}" y="{r.uniform(0,h-rh):.0f}" width="{rw:.0f}" height="{rh:.0f}" '
              f'fill="{cols[1]}" opacity="{r.uniform(.65,.88):.2f}" transform="rotate({r.uniform(-12,12):.1f} {w/2:.0f} {h/2:.0f})"/>')
    for c in cols[2:2 + n_strokes]:
        s.append(_stroke_path(r, w, h, c))
    s += _dots(r, r.randint(3, 7), w, h, cols[-1])
    return s


def art_person(name, w, h):
    """작가 프로필: 종이 바탕 + 인물 실루엣(머리·어깨) + 팔레트 배지."""
    r = random.Random(name)
    bg = r.choice(PAPER)
    cols = r.sample(INK, 3)
    s = [f'<rect width="{w}" height="{h}" fill="{bg}"/>']
    # 뒤쪽 은은한 빛 번짐
    s.append(f'<circle cx="{w*.5:.0f}" cy="{h*.42:.0f}" r="{min(w,h)*.42:.0f}" fill="{cols[0]}" opacity=".16"/>')
    # 어깨(사다리꼴)
    shw, shy = w * .62, h * .78
    s.append(f'<path d="M{w*.19:.0f} {h*1.05:.0f} Q{w*.5:.0f} {shy-shw*.32:.0f} {w*.81:.0f} {h*1.05:.0f} Z" fill="{cols[1]}" opacity=".9"/>')
    # 머리
    s.append(f'<circle cx="{w*.5:.0f}" cy="{h*.4:.0f}" r="{min(w,h)*.21:.0f}" fill="{cols[1]}" opacity=".9"/>')
    # 붓질 악센트 한 줄
    s.append(_stroke_path(r, w, h, cols[2], weight=.8, opacity=.5))
    s += _dots(r, 4, w, h, cols[0])
    s += _palette_badge(r, w * .80, h * .80, min(w, h) * .135, r.choice(BADGE), "#F9F6F1", "#1A283C")
    return "".join(s)


def art_mark(name, w, h):
    """브랜드·와이너리 프로필: 팔레트/엠블럼 중심의 평면적 마크."""
    r = random.Random(name)
    bg = r.choice(PAPER)
    ring = r.choice(BADGE)
    cols = r.sample(INK, 2)
    s = [f'<rect width="{w}" height="{h}" fill="{bg}"/>']
    s.append(f'<circle cx="{w*.5:.0f}" cy="{h*.5:.0f}" r="{min(w,h)*.4:.0f}" fill="{cols[0]}" opacity=".12"/>')
    s += _palette_badge(r, w * .5, h * .5, min(w, h) * .33, ring, "#F9F6F1", "#1A283C")
    s += _dots(r, 3, w, h, cols[1])
    return "".join(s)


def art_studio(name, w, h):
    """공간 커버: 이젤 위 캔버스(그림)와 팔레트 배지가 있는 작업실 장면."""
    r = random.Random(name)
    bg = r.choice(PAPER)
    cols = r.sample(INK, 5)
    s = [f'<rect width="{w}" height="{h}" fill="{bg}"/>']
    # 캔버스(프레임 + 안쪽 추상화)
    cw, ch = w * .46, h * .72
    cxp, cyp = w * .5 - cw / 2, h * .5 - ch / 2 - h * .03
    s.append(f'<rect x="{cxp-6:.0f}" y="{cyp-6:.0f}" width="{cw+12:.0f}" height="{ch+12:.0f}" fill="{cols[0]}" opacity=".9"/>')
    inner = "".join(_painterly(random.Random(name + "-in"), int(cw), int(ch), r.choice(PAPER), cols[1:], 2))
    s.append(f'<g transform="translate({cxp:.0f} {cyp:.0f})"><clipPath id="c{abs(hash(name))%99999}"><rect width="{cw:.0f}" height="{ch:.0f}"/></clipPath>'
              f'<g clip-path="url(#c{abs(hash(name))%99999})">{inner}</g></g>')
    # 이젤 다리 (삼각대)
    legy = cyp + ch + 6
    bx = w * .5
    for dx in (-.09, 0, .09):
        s.append(f'<line x1="{bx:.0f}" y1="{legy:.0f}" x2="{bx+dx*w:.0f}" y2="{h*.97:.0f}" stroke="{cols[0]}" stroke-width="{max(3,w*.006):.0f}" stroke-linecap="round"/>')
    # 좌우 여백에 붓질 악센트
    s.append(_stroke_path(r, w * .22, h, cols[2], weight=.7, opacity=.35))
    s += _dots(r, 3, w, h, cols[3])
    s += _palette_badge(r, w * .09, h * .87, min(w, h) * .08, r.choice(BADGE), "#F9F6F1", "#1A283C")
    return "".join(s)


def art_landscape(name, w, h):
    """포도밭 커버: 완만한 언덕 선 + 포도나무 줄 + 해."""
    r = random.Random(name)
    bg = r.choice(PAPER)
    greens = ["#246B4B", "#4BA294", "#8C6A5A"]
    s = [f'<rect width="{w}" height="{h}" fill="{bg}"/>',
         f'<circle cx="{w*.82:.0f}" cy="{h*.22:.0f}" r="{min(w,h)*.1:.0f}" fill="#FFB31A" opacity=".8"/>']
    bands = [(h * .55, greens[0]), (h * .72, greens[1]), (h * .88, greens[2])]
    for by, c in bands:
        wob = r.uniform(.02, .05) * h
        d = f"M0 {by:.0f} "
        for i in range(1, 6):
            x = w * i / 5
            y = by + (wob if i % 2 else -wob)
            d += f"Q{x-w/10:.0f} {y:.0f} {x:.0f} {by:.0f} "
        d += f"L{w:.0f} {h:.0f} L0 {h:.0f} Z"
        s.append(f'<path d="{d}" fill="{c}" opacity=".85"/>')
    for row in range(5):
        y = h * (.6 + row * .07)
        s.append(f'<line x1="0" y1="{y:.0f}" x2="{w:.0f}" y2="{y+h*.02:.0f}" stroke="#1A283C" stroke-width="2" opacity=".18"/>')
    s += _palette_badge(r, w * .09, h * .14, min(w, h) * .09, r.choice(BADGE), "#F9F6F1", "#1A283C")
    return "".join(s)


def art_shelf(name, w, h):
    """화방(브랜드) 커버: 선반 위에 놓인 물감·도구 상자들."""
    r = random.Random(name)
    bg = r.choice(PAPER)
    s = [f'<rect width="{w}" height="{h}" fill="{bg}"/>']
    shelf_y = h * .66
    s.append(f'<rect x="0" y="{shelf_y:.0f}" width="{w:.0f}" height="{max(6,h*.015):.0f}" fill="#1A283C" opacity=".4"/>')
    x = w * .08
    while x < w * .92:
        bw = r.uniform(.05, .09) * w
        bh = r.uniform(.22, .4) * h
        c = r.choice(INK)
        s.append(f'<rect x="{x:.0f}" y="{shelf_y-bh:.0f}" width="{bw:.0f}" height="{bh:.0f}" rx="{bw*.15:.0f}" fill="{c}" opacity="{r.uniform(.75,.95):.2f}"/>')
        x += bw * r.uniform(1.25, 1.6)
    s += _palette_badge(r, w * .9, h * .18, min(w, h) * .11, r.choice(BADGE), "#F9F6F1", "#1A283C")
    return "".join(s)


def art_piece(name, w, h):
    """게시물 사진: 작가가 올린 작품 자체(풍성한 추상 회화 + 작은 팔레트 각인)."""
    r = random.Random(name)
    bg = r.choice(PAPER)
    cols = r.sample(INK, 5)
    s = _painterly(r, w, h, bg, cols, 3)
    s += _palette_badge(r, w * .90, h * .90, min(w, h) * .065, r.choice(BADGE), "#F9F6F1", "#1A283C")
    return "".join(s)


def art_product(name, w, h):
    """한정 판매 상품: 액자에 담긴 판화/소품 느낌."""
    r = random.Random(name)
    bg = r.choice(PAPER)
    cols = r.sample(INK, 4)
    s = [f'<rect width="{w}" height="{h}" fill="{bg}"/>',
         f'<circle cx="{w*.5:.0f}" cy="{h*.5:.0f}" r="{min(w,h)*.42:.0f}" fill="{cols[0]}" opacity=".10"/>']
    fw, fh = w * .56, h * .56
    fx, fy = w * .5 - fw / 2, h * .5 - fh / 2
    s.append(f'<rect x="{fx-10:.0f}" y="{fy-10:.0f}" width="{fw+20:.0f}" height="{fh+20:.0f}" fill="{cols[1]}"/>')
    inner = "".join(_painterly(random.Random(name + "-in"), int(fw), int(fh), r.choice(PAPER), cols[2:] + cols[:2], 2))
    s.append(f'<g transform="translate({fx:.0f} {fy:.0f})">{inner}</g>')
    # 가격표 느낌의 작은 태그
    tag_w, tag_h = w * .14, h * .08
    tx, ty = w * .68, h * .76
    s.append(f'<rect x="{tx:.0f}" y="{ty:.0f}" width="{tag_w:.0f}" height="{tag_h:.0f}" rx="{tag_h*.2:.0f}" fill="#1A283C" opacity=".85"/>')
    s.append(f'<circle cx="{tx+tag_w*.18:.0f}" cy="{ty+tag_h*.5:.0f}" r="{tag_h*.12:.0f}" fill="#F9F6F1"/>')
    s += _palette_badge(r, w * .12, h * .12, min(w, h) * .07, r.choice(BADGE), "#F9F6F1", "#1A283C")
    return "".join(s)


def wrap(w, h, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" '
            f'preserveAspectRatio="xMidYMid slice">{body}</svg>\n')


def pick(name):
    if re.match(r"^artist\d*$", name):
        return art_person
    if name in ("brand", "winery"):
        return art_mark
    if re.match(r"^studio\d*$", name):
        return art_studio
    if name == "vineyard":
        return art_landscape
    if name == "brandcover":
        return art_shelf
    if re.match(r"^work\d+[ab]?$", name):
        return art_piece
    if re.match(r"^(card|drop)\d*$", name):
        return art_product
    return art_piece  # 못 알아본 이름은 작품 느낌으로 기본 처리


def dims_of(path):
    m = re.search(r'viewBox="0 0 (\d+) (\d+)"', path.read_text(encoding="utf-8"))
    return (int(m.group(1)), int(m.group(2))) if m else (400, 400)


# 1) 시드에 옛 picsum 주소가 남아 있으면 변환
if seed_path.exists():
    text = seed_path.read_text(encoding="utf-8")
    pat = re.compile(r"https://picsum\.photos/seed/([A-Za-z0-9_-]+)/(\d+)/(\d+)")
    made = set()

    def repl(m):
        name, w, h = m.group(1), int(m.group(2)), int(m.group(3))
        if name not in made:
            fn = pick(name)
            (out / f"{name}.svg").write_text(wrap(w, h, fn(name, w, h)), encoding="utf-8")
            made.add(name)
        return f"../assets/images/art/{name}.svg"

    new_text = pat.sub(repl, text)
    if new_text != text:
        seed_path.write_text(new_text, encoding="utf-8")
    if made:
        print(f"새 그림 {len(made)}개를 만들고 시드 주소를 바꿨어요.")

# 2) 이미 있는 그림을 전부 나들목 컨셉으로 다시 그림 (폭·높이는 그대로 유지)
redone = 0
for p in sorted(out.glob("*.svg")):
    name = p.stem
    w, h = dims_of(p)
    fn = pick(name)
    p.write_text(wrap(w, h, fn(name, w, h)), encoding="utf-8")
    redone += 1
print(f"그림 {redone}개를 나들목 컨셉(그림·작업실·팔레트)으로 다시 그렸어요.")
