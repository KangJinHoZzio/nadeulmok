"""data/db_seed.json -> assets/js/data.js
브라우저에서 파일을 더블클릭으로 열면(file://) JSON을 바로 읽을 수 없어서,
같은 내용을 window.NDM_DATA 변수로 감싼 JS 파일을 만듭니다.
사용: 이 폴더(nadeulmok)에서  python tools/build_data.py
"""
import json, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
seed = json.loads((root / "data" / "db_seed.json").read_text(encoding="utf-8"))
js = "/* 자동 생성 파일: data/db_seed.json 을 고친 뒤 python tools/build_data.py 로 다시 만드세요. */\n"
js += "window.NDM_DATA = " + json.dumps(seed, ensure_ascii=False, indent=0).replace("</", "<\\/") + ";\n"
(root / "assets" / "js" / "data.js").write_text(js, encoding="utf-8")
print("assets/js/data.js 생성 완료")
