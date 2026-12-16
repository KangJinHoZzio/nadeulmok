(function () {
  var SUPABASE_URL = 'https://YOUR-PROJECT.supabase.co';
  var SUPABASE_ANON_KEY = 'YOUR-ANON-KEY';
  var STORAGE_KEY = 'nadeulmok:lastVisitAt';
  var FIRST_VISIT_LOOKBACK_DAYS = 7;
  var CLOSE_ICON = '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg>';
  var SUPABASE_CONFIGURED = SUPABASE_URL.indexOf('YOUR-') === -1;

  /* 접속(브라우저 탭)마다 한 번만: 이미 띄웠으면 홈에 다시 와도 건너뜁니다.
     sessionStorage 는 탭이나 브라우저를 닫으면 지워져서, 새로 접속하면 다시 한 번 보입니다. */
  var SHOWN_KEY = 'nadeulmok:visitPopupShown';
  try { if (sessionStorage.getItem(SHOWN_KEY)) return; } catch (e) {}

  var saved = localStorage.getItem(STORAGE_KEY);
  var since = saved
    ? new Date(saved)
    : new Date(Date.now() - FIRST_VISIT_LOOKBACK_DAYS * 24 * 60 * 60 * 1000);

  /* 디자인 가이드 4-6 .sheet 팝업: 닫기(X) 버튼·바깥 누르기·Esc 로 닫힘 */
  function openSheet(bodyHtml) {
    try { sessionStorage.setItem(SHOWN_KEY, '1'); } catch (e) {}
    var bg = document.createElement('div');
    bg.className = 'sheet-bg fvd-bg';
    bg.innerHTML = '<div class="sheet fvd" role="dialog" aria-modal="true" aria-label="첫 방문 요약">' +
      '<button class="close" data-close aria-label="닫기">' + CLOSE_ICON + '</button>' + bodyHtml + '</div>';
    function close() { bg.remove(); document.removeEventListener('keydown', onKey); }
    function onKey(e) { if (e.key === 'Escape') close(); }
    document.addEventListener('keydown', onKey);
    bg.addEventListener('click', function (e) {
      if (e.target.closest('[data-skip-today]')) {
        try { localStorage.setItem(HIDE_KEY, today()); } catch (err) {}
        close();
        return;
      }
      if (e.target === bg || e.target.closest('[data-close]')) close();
    });
    document.body.appendChild(bg);
  }

  var ICO_POST = '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 5h16v11H9l-5 4z"/><path d="M8 9h8M8 12h5"/></svg>';
  var ICO_LIKE = '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"/></svg>';
  var ICO_SUB = '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="8" r="4"/><path d="M4 21c1-4 4-6 8-6s7 2 8 6"/></svg>';

  /* 팝업 전용 모양(파스텔 카드 수정안). 색·간격·글자는 모두 tokens.css 변수만 씁니다. */
  var STYLE = '' +
    /* PC·모바일 모두 화면 가운데, 기본 시트(440px)의 80% 크기 */
    '.fvd-bg{align-items:center;padding:var(--sp-4)}' +
    '.fvd{width:80%;max-width:352px;border-radius:var(--radius-lg);padding:var(--sp-5) var(--sp-4) var(--sp-3)}' +
    '.fvd .close{background:var(--gray-soft);width:32px;height:32px;top:var(--sp-3);right:var(--sp-3)}' +
    '.fvd h2{font-size:18px}' +
    '.fvd h2{margin:4px 0 0}' +
    '.fvd-chips{display:flex;gap:var(--sp-2);margin-top:var(--sp-4)}' +
    '.fvd-chip{position:relative;flex:1;min-width:0;border:1.5px solid;border-radius:var(--radius);' +
      'padding:var(--sp-6) var(--sp-1) var(--sp-3);text-align:center}' +
    '.fvd-chip .ico{width:24px;height:24px}' +
    '.fvd-chip strong{display:block;font-size:22px;line-height:1.1;margin-top:var(--sp-1);font-weight:800}' +
    '.fvd-chip .lbl{display:block;margin-top:2px;font-size:var(--fs-xs);font-weight:700}' +
    '.fvd-new{position:absolute;top:4px;right:4px;line-height:1.4;font-size:10px;font-weight:800;' +
      'padding:2px var(--sp-2);border-radius:var(--radius-pill);background:color-mix(in srgb, var(--green) 80%, var(--card));color:var(--card)}' +
    '.fvd-cta{margin-top:var(--sp-4);min-height:var(--tap)}' +
    '.fvd-skip{display:block;margin:var(--sp-1) auto 0;background:none;border:0;color:var(--muted);' +
      'font-size:var(--fs-sm);cursor:pointer;min-height:var(--tap);padding:0 var(--sp-3)}' +
    '.fvd-skip:hover{color:var(--ink);text-decoration:underline}';
  function addStyle() {
    if (document.getElementById('fvd-style')) return;
    var st = document.createElement('style');
    st.id = 'fvd-style';
    st.textContent = STYLE;
    document.head.appendChild(st);
  }

  /* "오늘 하루 보지 않기": 이 기기 날짜로 오늘이면 새 접속에서도 건너뜁니다. */
  var HIDE_KEY = 'nadeulmok:visitPopupHideDate';
  function today() {
    var d = new Date();
    return d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate();
  }
  try { if (localStorage.getItem(HIDE_KEY) === today()) return; } catch (e) {}

  /* 항목별 색(새 글 Coral, 좋아요 Amber, 구독자 Green)과, 가장 많이 늘었을 때 아래 버튼이 갈 곳 */
  var ITEMS = [
    { key: 'new_posts', label: '새 글', icon: ICO_POST, soft: 'var(--coral-soft)', ink: 'var(--coral-ink)', line: 'var(--coral)',
      cta: '새 글 보기', href: 'my-rooms.html' },
    { key: 'new_likes', label: '새 좋아요', icon: ICO_LIKE, soft: 'var(--amber-soft)', ink: 'var(--amber-ink)', line: 'var(--amber)',
      cta: '내 공간 보기', href: 'my-rooms.html' },
    { key: 'new_subscribers', label: '새 구독자', icon: ICO_SUB, soft: 'var(--green-soft)', ink: 'var(--green)', line: 'var(--green)',
      cta: '구독자 확인하기', href: 'studio.html' }
  ];

  function chip(item, count) {
    return '<div class="fvd-chip" style="background:' + item.soft + ';color:' + item.ink +
      ';border-color:color-mix(in srgb, ' + item.line + ' 35%, transparent)">' +
      (count ? '<span class="fvd-new">NEW</span>' : '') +
      '<div aria-hidden="true">' + item.icon + '</div>' +
      '<strong>' + (count ? '+' + count : '0') + '</strong><span class="lbl">' + item.label + '</span></div>';
  }

  function render(data) {
    addStyle();
    var top = null;
    ITEMS.forEach(function (it) {
      var n = data[it.key] || 0;
      if (n && (!top || n > (data[top.key] || 0))) top = it;
    });
    openSheet(
      '<span class="muted small">지난 방문 이후</span>' +
      '<h2>이런 일이 있었어요</h2>' +
      '<div class="fvd-chips">' +
        ITEMS.map(function (it) { return chip(it, data[it.key] || 0); }).join('') +
      '</div>' +
      (top ? '<a class="btn primary block fvd-cta" href="' + top.href + '">새 소식 확인하기</a>' : '') +
      '<button type="button" class="fvd-skip" data-skip-today>오늘 하루 보지 않기</button>'
    );
  }

  if (!SUPABASE_CONFIGURED) {
    /* 임시 테스트용: Supabase 연결 전까지, 이 브라우저(localStorage)에 쌓인
       내 좋아요·댓글·구독 수로 팝업을 미리 테스트합니다. Supabase 연동되면 이 블록은 지웁니다. */
    try {
      var demo = JSON.parse(localStorage.getItem('nadeulmok_state_v1') || '{}');
      var demoData = {
        new_posts: (demo.comments || []).length,
        new_likes: (demo.likes || []).length,
        new_subscribers: (demo.subs || []).length
      };
      if (demoData.new_posts || demoData.new_likes || demoData.new_subscribers) {
        render(demoData);
      } else {
        console.info('[첫 방문 대시보드] Supabase 설정이 아직 없고, 테스트할 로컬 활동도 없어서 건너뜁니다.');
      }
    } catch (e) {
      console.info('[첫 방문 대시보드] 로컬 테스트 데이터를 읽지 못했어요.');
    }
    return;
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
      openSheet('<h2>지난 방문 이후 새 소식</h2><p class="muted small" style="margin-top:var(--sp-3)">방문 요약을 불러오지 못했어요.</p>');
    });
})();
