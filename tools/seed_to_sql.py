"""data/db_seed.json -> supabase/seed.sql (시연 데이터 넣기)
         + supabase/setup_once.sql (빈 Supabase 프로젝트에 한 번 붙여 넣는 파일: 0001 + 0002 + seed)
사용: python tools/seed_to_sql.py

- 시드 회원 id(u1, h01 …)는 DB에서 uuid라서 md5('nadeulmok-seed:u1') 로 바꿉니다.
  (0002의 claim_demo_starter 함수도 같은 규칙을 씁니다.)
- 시드에는 있지만 표에 없는 칸은 넣지 않습니다.
"""
import hashlib, json, pathlib, uuid

root = pathlib.Path(__file__).resolve().parent.parent
seed = json.loads((root / "data" / "db_seed.json").read_text(encoding="utf-8"))
schema = json.loads((root / "data" / "db_schema.json").read_text(encoding="utf-8"))["tables"]
EXTRA_COLS = {"rooms": ["genre_group", "area", "mood"]}  # 0002에서 더한 칸
USER_COLS = {"user_id", "host_user_id"}


def seed_uuid(sid):
    return str(uuid.UUID(hashlib.md5(f"nadeulmok-seed:{sid}".encode()).hexdigest()))


def coltype(table, col):
    if col == "mood":
        return "text[]"
    if col in ("genre_group", "area") and table == "rooms":
        return "text"
    spec = schema[table]["columns"][col]
    if spec.startswith("->"):
        return "fk"
    return spec.split()[0].rstrip(":")


def lit(v, ty):
    if v is None:
        return "null"
    if ty == "text[]":
        return "array[" + ", ".join(lit(x, "text") for x in v) + "]::text[]" if v else "'{}'::text[]"
    if ty == "jsonb":
        return "'" + json.dumps(v, ensure_ascii=False).replace("'", "''") + "'::jsonb"
    if ty == "bool":
        return "true" if v else "false"
    if ty == "int" and isinstance(v, (int, float)):
        return str(int(v))
    return "'" + str(v).replace("'", "''") + "'"


ORDER = ["users", "rooms", "tiers", "follows", "subscriptions", "posts", "comments", "experiences",
         "experience_slots", "visit_passes", "bookings", "products", "orders", "payments", "notifications", "reports"]
out = ["-- 나들목 시연 데이터 (data/db_seed.json 에서 자동 생성: python tools/seed_to_sql.py)",
       "-- 0001, 0002 다음에 실행합니다. 시드 회원 id는 md5('nadeulmok-seed:<id>')::uuid 로 바꿔 넣습니다.", ""]
deferred = []
for t in ORDER:
    rows = seed.get(t) or []
    if not rows:
        continue
    cols = [c for c in schema[t]["columns"] if not c.startswith("_")] + EXTRA_COLS.get(t, [])
    used = [c for c in cols if any(c in r for r in rows)]
    vals = []
    for r in rows:
        cells = []
        for c in used:
            v = r.get(c)
            if t == "users" and c == "id" or c in USER_COLS:
                cells.append("null" if v is None else f"'{seed_uuid(v)}'")
            elif t == "visit_passes" and c == "used_booking_id":
                cells.append("null")  # 예약을 넣은 뒤 아래에서 채움 (서로 가리키는 칸)
                if v:
                    deferred.append(f"update visit_passes set used_booking_id = {lit(v, 'text')} where id = {lit(r['id'], 'text')};")
            else:
                cells.append(lit(v, coltype(t, c)))
        vals.append("  (" + ", ".join(cells) + ")")
    out.append(f"insert into {t} ({', '.join(used)}) values\n" + ",\n".join(vals) + ";\n")
out += deferred + [""]
seed_sql = "\n".join(out)
(root / "supabase" / "seed.sql").write_text(seed_sql, encoding="utf-8")

mig = root / "supabase" / "migrations"
parts = [
    "-- 나들목 Supabase 한 번에 설정하기 (자동 생성: python tools/seed_to_sql.py)",
    "-- 빈 Supabase 프로젝트의 SQL Editor에 이 파일 전체를 붙여 넣고 Run 을 한 번 누릅니다.",
    "-- 표 16개 + 좋아요 표, 접근 규칙(RLS), 예약 함수, 시연 데이터가 들어갑니다.",
    "-- 중간에 오류가 나면 아무것도 바뀌지 않습니다(한 묶음으로 실행). 이미 실행한 프로젝트에서 다시 돌리면 '이미 있음' 오류가 납니다.",
    "",
    "begin;",
    "",
    "-- ===== supabase/migrations/0001_init.sql =====",
    (mig / "0001_init.sql").read_text(encoding="utf-8"),
    "-- ===== supabase/migrations/0002_connect_site.sql =====",
    (mig / "0002_connect_site.sql").read_text(encoding="utf-8"),
    "-- ===== supabase/seed.sql =====",
    seed_sql,
    "commit;",
    "",
]
(root / "supabase" / "setup_once.sql").write_text("\n".join(parts), encoding="utf-8")
print("생성: supabase/seed.sql, supabase/setup_once.sql")
