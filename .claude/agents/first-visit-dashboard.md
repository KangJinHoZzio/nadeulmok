# 나들목 첫 방문 대시보드

이 문서는 나들목 사이트 홈(`site/index.html`)에 "첫 방문 대시보드"를 만들거나 고칠 때 Claude에게 붙여 넣어 쓰는 작업 지침입니다.

## 목적

방문자가 홈에 들어오면, 마지막 방문 이후 생긴 **새 글, 새 좋아요, 새 구독자 수**를 보여줍니다.

- 실행 시점: 홈 화면이 열릴 때 1회 (버튼 없음)
- AI 모델 호출: 없음 (DB 집계만 사용)

## 구성 요소

1. **Supabase 집계 함수** `first_visit_summary(since timestamptz)`: 숫자 3개를 JSON으로 반환합니다.
2. **스크립트** `assets/js/first-visit-dashboard.js`: 마지막 방문 시각을 읽고 함수를 호출한 뒤 결과를 그립니다.
3. **홈 화면 삽입 위치**: 아래 두 줄을 `site/index.html`의 원하는 곳에 넣습니다.

```html
<section id="first-visit-dashboard"></section>
<script src="assets/js/first-visit-dashboard.js"></script>
```

## 작업 순서

1. 프로젝트의 `supabase/` 폴더와 `data/db_schema.json`에서 `posts`, `likes`, `subscriptions` 테이블명과 `created_at` 컬럼을 확인합니다. 다르면 아래 SQL을 맞춰 고칩니다.
2. `posts`에 `status` 컬럼이 있으면 집계 조건에 `status = 'published'`를 추가합니다.
3. 아래 SQL을 Supabase SQL 편집기에서 실행합니다.
4. 스크립트의 `SUPABASE_URL`, `SUPABASE_ANON_KEY`를 프로젝트 값으로 바꿉니다. **anon 공개 키만 사용하고 service_role 키는 넣지 않습니다.**
5. 화면 값은 `textContent`로 넣습니다. `innerHTML`에 사용자 입력을 넣지 않습니다.
6. 처음 방문한 사람은 최근 7일 기준으로 집계합니다.
7. 조회가 성공했을 때만 방문 시각을 갱신합니다.

## 집계 SQL

```sql
create or replace function public.first_visit_summary(since timestamptz)
returns json
language sql
stable
security definer
set search_path = public
as $$
  select json_build_object(
    'new_posts',
      (select count(*) from posts
        where created_at > since
        -- and status = 'published'
      ),
    'new_likes',
      (select count(*) from likes where created_at > since),
    'new_subscribers',
      (select count(*) from subscriptions where created_at > since)
  );
$$;

grant execute on function public.first_visit_summary(timestamptz) to anon, authenticated;
```

## 스크립트

```js
(function () {
  var SUPABASE_URL = 'https://YOUR-PROJECT.supabase.co';
  var SUPABASE_ANON_KEY = 'YOUR-ANON-KEY';
  var STORAGE_KEY = 'nadeulmok:lastVisitAt';
  var FIRST_VISIT_LOOKBACK_DAYS = 7;

  var root = document.getElementById('first-visit-dashboard');
  if (!root) return;
  if (SUPABASE_URL.indexOf('YOUR-') !== -1) {
    console.info('[첫 방문 대시보드] Supabase 설정이 아직 없어서 건너뜁니다.');
    return;
  }

  var saved = localStorage.getItem(STORAGE_KEY);
  var since = saved
    ? new Date(saved)
    : new Date(Date.now() - FIRST_VISIT_LOOKBACK_DAYS * 24 * 60 * 60 * 1000);

  function el(tag, cls, text) {
    var node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text != null) node.textContent = text;
    return node;
  }

  function render(data) {
    root.innerHTML = '';
    var wrap = el('div', 'card first-visit');
    wrap.appendChild(el('h3', null, '지난 방문 이후 새 소식'));
    var grid = el('div', 'grid three');
    [
      ['새 글', data.new_posts],
      ['새 좋아요', data.new_likes],
      ['새 구독자', data.new_subscribers]
    ].forEach(function (it) {
      var box = el('div', 'stat');
      box.appendChild(el('span', 'muted', it[0]));
      box.appendChild(el('strong', null, String(it[1] || 0)));
      grid.appendChild(box);
    });
    wrap.appendChild(grid);
    root.appendChild(wrap);
  }

  fetch(SUPABASE_URL + '/rest/v1/rpc/first_visit_summary', {
    method: 'POST',
    headers: {
      apikey: SUPABASE_ANON_KEY,
      Authorization: 'Bearer ' + SUPABASE_ANON_KEY,
      'Content-Type': 'application/json'
    },
    body: JSON.stringify({ since: since.toISOString() })
  })
    .then(function (res) {
      if (!res.ok) throw new Error('HTTP ' + res.status);
      return res.json();
    })
    .then(function (data) {
      render(data);
      localStorage.setItem(STORAGE_KEY, new Date().toISOString());
    })
    .catch(function (err) {
      console.warn('[첫 방문 대시보드]', err);
      root.innerHTML = '';
      root.appendChild(el('p', 'small muted', '방문 요약을 불러오지 못했어요.'));
    });
})();
```

## 확인 체크리스트

- [ ] 테이블명과 컬럼명이 실제 스키마와 일치하는가
- [ ] `posts`에 `status` 컬럼이 있으면 공개 글만 세는가
- [ ] anon 호출이 RLS 때문에 막히지 않는가
- [ ] 키에 service_role 값이 없는가
- [ ] 설정 전(`YOUR-` 값)에는 에러 없이 건너뛰는가
- [ ] 실패 시 "방문 요약을 불러오지 못했어요."가 나오는가

## 하지 말 것

- AI 모델을 이 기능에 호출하지 않습니다.
- 숫자 이외의 사용자 정보를 반환하지 않습니다.
- 버튼 클릭마다 다시 집계하지 않습니다. 페이지 로드 시 1회만 실행합니다.
