"""data/db_schema.json -> supabase/migrations/0001_init.sql (개발 시작용 초안)
사용: python tools/schema_to_sql.py
"""
import json, pathlib, re
root = pathlib.Path(__file__).resolve().parent.parent
sch = json.loads((root / "data" / "db_schema.json").read_text(encoding="utf-8"))
T = sch["tables"]
def coltype(table, name, spec):
    m = re.match(r"->\s*(\w+)\.(\w+)", spec)
    if m:
        ref_t, ref_c = m.groups()
        ref_spec = T[ref_t]["columns"][ref_c]
        base = "uuid" if ref_spec.startswith("uuid") else "text"
        null = "" if "|null" in spec or "경우" in spec else " not null"
        return f"{base}{null} references {ref_t}({ref_c})"
    t = spec.split()[0].rstrip(":")
    t = {"int": "integer", "bool": "boolean"}.get(t, t)
    extra = ""
    if "PK" in spec: extra += " primary key" + (" default gen_random_uuid()" if t == "uuid" else "")
    if "unique" in spec: extra += " unique"
    if t == "timestamptz" and name == "created_at": extra += " default now()"
    chk = re.match(r"text:\s*([\w|]+)", spec)
    if chk:
        vals = ", ".join(f"'{v}'" for v in chk.group(1).split("|"))
        extra += f" check ({name} in ({vals}))"
    return t + extra
order = ["users","rooms","tiers","follows","subscriptions","posts","comments","experiences","experience_slots","visit_passes","bookings","products","orders","payments","notifications","reports"]
out = ["-- 나들목 DB 초안 (data/db_schema.json 에서 자동 생성). Supabase SQL Editor에 붙여 넣어 실행합니다.",
       "-- 주의: 개발자가 검토한 뒤 쓰세요. RLS 정책은 아래 '접근 규칙'을 보고 직접 작성해야 합니다.", ""]
deferred = []
for t in order:
    cols, pk = [], None
    for name, spec in T[t]["columns"].items():
        if name == "_pk":
            pk = spec.strip("()"); continue
        ty = coltype(t, name, spec)
        if t == "visit_passes" and name == "used_booking_id":
            ty = "text"; deferred.append("alter table visit_passes add constraint visit_passes_used_booking_fk foreign key (used_booking_id) references bookings(id);")
        cols.append(f"  {name} {ty}")
    if pk: cols.append(f"  primary key ({pk})")
    out.append(f"-- {T[t]['description']}")
    out.append(f"create table {t} (\n" + ",\n".join(cols) + "\n);\n")
out += deferred + [""]
out.append("-- 행 단위 권한(RLS) 켜기. 정책은 아래 규칙을 보고 추가하세요.")
out += [f"alter table {t} enable row level security;" for t in order]
out.append("\n/* 접근 규칙 (db_schema.json access_rules)")
out += [" - " + r for r in sch.get("access_rules", [])]
out.append("*/")
dst = root / "supabase" / "migrations" / "0001_init.sql"
dst.write_text("\n".join(out) + "\n", encoding="utf-8")
print("생성:", dst)
