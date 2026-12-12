/* 나들목 정적 사이트 공통 스크립트
 * - 데이터: assets/js/data.js 의 window.NDM_DATA (data/db_seed.json 과 같은 내용)
 * - 내 활동(로그인, 팔로우, 구독, 예약, 댓글): 이 브라우저의 localStorage 에만 저장됩니다.
 * - 각 페이지는 <body data-page="..."> 값으로 아래 PAGES 의 화면 함수를 부릅니다.
 */
(function () {
  "use strict";
  const D = window.NDM_DATA;

  /* ───────── 시연 기준 시각 ─────────
   * 회차가 "콜렉터 먼저 열림 / 일반 공개 / 오픈 전"으로 골고루 보이도록 시각을 고정합니다.
   * 실제 시각으로 보려면 아래 줄을 new Date() 로 바꾸세요. */
  const NOW = new Date("2026-12-28T12:00:00+09:00");
  const COLLECTOR_PRICE = 19000;
  const DEMO_USER_ID = "u1"; // 로그인하면 시드의 '그림산책'(이하람의 공간 콜렉터)으로 들어갑니다.

  /* ───────── 작은 도구 ───────── */
  const $ = (s, el = document) => el.querySelector(s);
  const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const won = (n) => (n === 0 ? "무료" : n.toLocaleString("ko-KR") + "원");
  const qs = (k) => new URLSearchParams(location.search).get(k);
  const d = (iso) => new Date(iso);
  const DAYS = ["일", "월", "화", "수", "목", "금", "토"];
  // 날짜는 PC 시간대와 상관없이 한국 시각(KST)으로 보여 줍니다.
  const kst = (iso) => new Date(d(iso).getTime() + 9 * 3600e3);
  const fmt = (iso, withTime = true) => {
    const t = kst(iso);
    const s = `${t.getUTCMonth() + 1}월 ${t.getUTCDate()}일 (${DAYS[t.getUTCDay()]})`;
    return withTime ? `${s} ${String(t.getUTCHours()).padStart(2, "0")}:${String(t.getUTCMinutes()).padStart(2, "0")}` : s;
  };
  const quarterOf = (iso) => { const t = kst(iso); return `${t.getUTCFullYear()}-Q${Math.floor(t.getUTCMonth() / 3) + 1}`; };
  function toast(msg) {
    const el = document.createElement("div");
    el.className = "toast"; el.textContent = msg;
    document.body.appendChild(el); setTimeout(() => el.remove(), 2200);
  }

  /* ───────── 데이터 조회 ───────── */
  const byId = (arr, id) => arr.find((x) => x.id === id);
  const room = (id) => byId(D.rooms, id);
  const tierOf = (roomId) => D.tiers.find((t) => t.room_id === roomId);
  const expOf = (roomId) => D.experiences.find((e) => e.room_id === roomId);
  const slotsOf = (roomId) => { const e = expOf(roomId); return e ? D.experience_slots.filter((s) => s.experience_id === e.id).sort((a, b) => d(a.start_at) - d(b.start_at)) : []; };
  const roomOfSlot = (slot) => { const e = byId(D.experiences, slot.experience_id); return e ? room(e.room_id) : null; };
  const postsOf = (roomId) => allPosts().filter((p) => p.room_id === roomId).sort((a, b) => d(b.created_at) - d(a.created_at));
  const userName = (id) => (byId(D.users, id) || {}).nickname || "이용자";

  /* ───────── 내 상태 (localStorage) ───────── */
  const KEY = "nadeulmok_state_v1";
  const blank = () => ({ user: null, follows: [], likes: [], subs: [], bookings: [], comments: [], posts: [], passes: [], orders: [], slotDelta: {} });
  let S;
  try { S = Object.assign(blank(), JSON.parse(localStorage.getItem(KEY) || "{}")); } catch (e) { S = blank(); }
  const save = () => localStorage.setItem(KEY, JSON.stringify(S));
  const loggedIn = () => !!S.user;
  const isFollowing = (rid) => S.follows.includes(rid);
  const activeSub = (rid) => S.subs.find((s) => s.room_id === rid && s.status !== "ended");
  const isCollector = (rid) => !!activeSub(rid);
  const allPosts = () => D.posts.concat(S.posts);
  const bookedCount = (slot) => slot.booked + (S.slotDelta[slot.id] || 0);

  function login(provider) {
    // 데모: 시드의 u1(그림산책) 계정과 그 사람의 팔로우·구독·예약을 불러옵니다.
    const u = byId(D.users, DEMO_USER_ID);
    S.user = { id: u.id, nickname: u.nickname, provider };
    D.follows.filter((f) => f.user_id === u.id).forEach((f) => { if (!S.follows.includes(f.room_id)) S.follows.push(f.room_id); });
    D.subscriptions.filter((s) => s.user_id === u.id).forEach((s) => { if (!S.subs.find((x) => x.id === s.id)) S.subs.push({ ...s }); });
    D.visit_passes.filter((p) => p.user_id === u.id).forEach((p) => { if (!S.passes.find((x) => x.id === p.id)) S.passes.push({ ...p }); });
    D.bookings.filter((b) => b.user_id === u.id).forEach((b) => { if (!S.bookings.find((x) => x.id === b.id)) S.bookings.push({ ...b }); });
    save();
  }
  function logout() { S = blank(); save(); location.reload(); }
  window.NDM_RESET = logout;

  /* 로그인이 필요한 행동: 로그인 안 했으면 시트를 띄우고, 로그인 후 원래 행동을 이어서 처리 */
  function requireLogin(reason, then) {
    if (loggedIn()) return then();
    openLoginSheet(reason, then);
  }
  function openLoginSheet(reason, then) {
    const bg = document.createElement("div");
    bg.className = "sheet-bg";
    bg.innerHTML = `<div class="sheet" role="dialog" aria-label="로그인 안내">
      <h2>${esc(reason || "로그인하고 이어서 할까요?")}</h2>
      <p class="muted small">로그인 없이도 모든 공간과 글을 볼 수 있어요. 팔로우·댓글·예약·구독할 때만 로그인하면 돼요. 간편 로그인 한 번이면 메이트(무료 회원)가 돼요.</p>
      <button class="sns kakao" data-p="kakao">카카오로 계속하기</button>
      <button class="sns naver" data-p="naver">네이버로 계속하기</button>
      <button class="sns apple" data-p="apple">Apple로 계속하기</button>
      <button class="btn block" style="margin-top:12px;border:0" data-close>나중에 할게요</button>
      <p class="muted small" style="margin-top:10px">데모에서는 어느 버튼이든 시연 계정 '그림산책'으로 로그인돼요.</p></div>`;
    bg.addEventListener("click", (e) => {
      if (e.target === bg || e.target.hasAttribute("data-close")) return bg.remove();
      const p = e.target.getAttribute("data-p");
      if (p) { login(p); bg.remove(); renderChrome(); if (then) then(); else location.reload(); }
    });
    document.body.appendChild(bg);
  }

  /* ───────── 공통 틀: 상단 바, 하단 탭, 바닥글 ───────── */
  const LOGO = `<svg viewBox="0 0 40 40" aria-hidden="true"><rect width="40" height="40" rx="10" fill="#1A283C"/><path d="M4 28 C14 26 22 18 36 10" stroke="#FF5A36" stroke-width="5" fill="none" stroke-linecap="round"/><path d="M6 10 C16 14 24 24 34 32" stroke="#FFB31A" stroke-width="5" fill="none" stroke-linecap="round"/><path d="M20 4 V36" stroke="#246B4B" stroke-width="5" stroke-linecap="round"/><circle cx="20" cy="20" r="4.5" fill="#F9F6F1"/></svg>`;
  const ICON = {
    home: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1z"/></svg>`,
    search: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4"/></svg>`,
    about: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="9"/><path d="M12 8h.01M11 12h1v5h1"/></svg>`,
    my: `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="12" cy="8" r="4"/><path d="M4 21c1-4 4-6 8-6s7 2 8 6"/></svg>`,
  };
  function renderChrome() {
    const page = document.body.dataset.page || "";
    const nav = [["index.html", "홈", "home"], ["search.html", "탐색", "search"], ["about.html", "나들목 소개", "about"], ["my.html", "MY", "my"]];
    const tabOn = (k) => (page === k || (k === "home" && page === "home") || (k === "my" && page.startsWith("my")) ? "on" : "");
    let top = $("#topbar");
    if (!top) { top = document.createElement("header"); top.id = "topbar"; document.body.prepend(top); }
    top.className = "topbar";
    top.innerHTML = `<div class="wrap">
      <a class="logo" href="index.html">${LOGO}<span>나들목</span></a>
      <nav class="topnav">${nav.map(([h, t, k]) => `<a href="${h}" class="${tabOn(k)}">${t}</a>`).join("")}</nav>
      <div class="top-right">${loggedIn()
        ? `<a class="btn sm" href="my.html">${esc(S.user.nickname)}님</a>`
        : `<button class="btn sm primary" id="loginBtn">로그인</button>`}</div></div>`;
    const lb = $("#loginBtn"); if (lb) lb.onclick = () => openLoginSheet("나들목에 오신 걸 환영해요");
    let flag = $("#demoFlag");
    if (!flag) { flag = document.createElement("div"); flag.id = "demoFlag"; flag.className = "demo-flag"; top.before(flag); }
    flag.innerHTML = `시연용 화면이에요. 작가·가격·수치는 모두 예시이고, 결제는 실제로 일어나지 않아요. 시연 기준 시각 ${fmt(NOW.toISOString())} · <a href="#" id="resetDemo">시연 초기화</a>`;
    $("#resetDemo").onclick = (e) => { e.preventDefault(); logout(); };
    let tab = $("#bottomtab");
    if (!tab) { tab = document.createElement("nav"); tab.id = "bottomtab"; tab.className = "bottomtab"; document.body.appendChild(tab); }
    tab.innerHTML = nav.map(([h, t, k]) => `<a href="${h}" class="${tabOn(k)}">${ICON[k]}<span>${t.replace("나들목 ", "")}</span></a>`).join("");
    if (!$("footer.foot")) {
      const f = document.createElement("footer"); f.className = "foot";
      f.innerHTML = `<div class="wrap row between"><span>나들목 · 취향으로 들어가는 길목</span><span><a href="studio.html">운영자 스튜디오</a> · <a href="admin.html">관리자</a> · <a href="../index.html">폴더 시작 화면</a></span></div>`;
      $("main").after(f);
    }
  }

  /* ───────── 조각 화면 ───────── */
  const roomCard = (r) => `<a class="card room-card" href="room.html?id=${r.id}">
      <div class="thumb" style="background-image:url('${esc(r.cover_image_url)}')"></div>
      <div class="body"><div class="row between"><span class="name">${esc(r.name)}</span>${r.status === "coming_soon" ? `<span class="badge gray">준비 중</span>` : isCollector(r.id) ? `<span class="badge green">콜렉터</span>` : ""}</div>
      <div class="meta">${esc(r.category)} · ${esc(r.region)}</div><div class="intro">${esc(r.intro)}</div></div></a>`;

  /* 회차 상태: 마감 / 콜렉터 먼저 예약 기간 / 일반 공개 / 오픈 전 */
  function slotState(slot, rid) {
    const left = slot.capacity - bookedCount(slot);
    const col = isCollector(rid);
    if (left <= 0) return { ok: false, label: "마감", badge: "gray", left };
    if (NOW < d(slot.early_open_at)) return { ok: false, label: `콜렉터 오픈 ${fmt(slot.early_open_at)}`, badge: "gray", left };
    if (NOW < d(slot.public_open_at)) return col
      ? { ok: true, label: "콜렉터 먼저 예약 중", badge: "green", left }
      : { ok: false, label: `일반 공개 ${fmt(slot.public_open_at)}`, badge: "", left, collectorOnly: true };
    return { ok: true, label: "예약 가능", badge: "coral", left };
  }
  function slotRow(slot, rid, showRoom) {
    const st = slotState(slot, rid); const r = room(rid);
    const mine = S.bookings.find((b) => b.slot_id === slot.id && b.status !== "canceled");
    return `<div class="slot"><div>
        ${showRoom ? `<a href="room.html?id=${rid}" class="small muted">${esc(r.name)} · ${esc(r.region)}</a><br>` : ""}
        <span class="when">${fmt(slot.start_at)}</span> <span class="muted small">${slot.duration_min}분 · 남은 자리 ${st.left}/${slot.capacity}</span><br>
        <span class="badge ${st.badge}">${esc(st.label)}</span> <span class="small">${won(slot.price)}</span></div>
      ${mine ? `<a class="btn sm green" href="my-bookings.html">예약됨</a>`
        : st.ok ? `<a class="btn sm primary" href="book.html?slot=${slot.id}">예약</a>`
        : st.collectorOnly ? `<a class="btn sm" href="subscribe.html?id=${rid}">콜렉터로 먼저 예약</a>`
        : `<button class="btn sm" disabled>대기</button>`}</div>`;
  }
  function collectorCard(r) {
    const t = tierOf(r.id); if (!t) return "";
    const seats = r.subscriber_count + (S.subs.some((s) => s.room_id === r.id && s._new) ? 1 : 0);
    const col = isCollector(r.id);
    return `<div class="card pad collector-card"><div class="row between"><span class="badge green">콜렉터</span><span class="small muted">정원 ${seats}/${t.capacity}</span></div>
      <div class="seats"><i style="width:${Math.min(100, (seats / t.capacity) * 100)}%"></i></div>
      <div class="price">월 ${won(t.price_monthly)}</div><div class="small muted">연간 ${won(t.price_yearly)} (2개월 무료, 제안)</div>
      <ul class="benefits">${t.benefits.map((b) => `<li>${esc(b)}</li>`).join("")}</ul>
      ${col ? `<a class="btn block green" href="my-subscriptions.html">구독 중 · 관리</a>` : `<a class="btn block primary" href="subscribe.html?id=${r.id}">콜렉터 구독하기</a>`}
      <p class="small muted" style="margin:10px 0 0">메이트(무료)도 모든 글과 영상을 볼 수 있어요.</p></div>`;
  }
  function postCard(p, full) {
    const r = room(p.room_id);
    const liked = S.likes.includes(p.id);
    const comments = D.comments.filter((c) => c.post_id === p.id).length + S.comments.filter((c) => c.post_id === p.id).length;
    const media = (p.media || []).filter((m) => m.kind === "image");
    return `<article class="card post">
      ${media.length ? `<div class="media">${media.map((m) => `<img loading="lazy" src="${esc(m.url)}" alt="">`).join("")}</div>` : ""}
      <div class="body"><div class="row between small muted"><a href="room.html?id=${r.id}"><b style="color:var(--ink)">${esc(r.name)}</b> · ${esc(r.category)}</a><span>${fmt(p.created_at, false)}</span></div>
      ${p.type === "schedule" ? `<span class="badge">방문 일정</span>` : ""}
      ${p.title ? `<h3 style="margin-top:8px">${esc(p.title)}</h3>` : ""}
      <p style="margin-top:6px">${esc(p.content)}</p>
      <div class="actions"><button data-like="${p.id}" class="${liked ? "liked" : ""}">♥ ${p.like_count + (liked ? 1 : 0)}</button>
      ${full ? `<span>댓글 ${comments}</span>` : `<a href="post.html?id=${p.id}">댓글 ${comments}</a>`}</div></div></article>`;
  }
  function bindLikes(root = document) {
    root.querySelectorAll("[data-like]").forEach((b) => (b.onclick = () => requireLogin("좋아요를 누르려면 로그인해 주세요", () => {
      const id = b.dataset.like; const i = S.likes.indexOf(id);
      i >= 0 ? S.likes.splice(i, 1) : S.likes.push(id); save(); PAGES[document.body.dataset.page]();
    })));
  }
  function qrHtml(code) {
    let h = 0; for (const c of code) h = (h * 31 + c.charCodeAt(0)) >>> 0;
    let cells = "";
    for (let y = 0; y < 21; y++) for (let x = 0; x < 21; x++) {
      const finder = (x < 7 && y < 7) || (x > 13 && y < 7) || (x < 7 && y > 13);
      let on;
      if (finder) { const fx = x > 13 ? x - 14 : x, fy = y > 13 ? y - 14 : y; on = fx === 0 || fx === 6 || fy === 0 || fy === 6 || (fx > 1 && fx < 5 && fy > 1 && fy < 5); }
      else { h = (h * 1103515245 + 12345) >>> 0; on = (h >> 16) % 2 === 0; }
      cells += `<i class="${on ? "" : "o"}"></i>`;
    }
    return `<div class="qr" aria-label="입장 QR (예시)">${cells}</div>`;
  }
  function roomTabs(r, on) {
    return `<nav class="tabs"><a href="room.html?id=${r.id}" class="${on === "feed" ? "on" : ""}">피드</a>
      <a href="room-experiences.html?id=${r.id}" class="${on === "exp" ? "on" : ""}">작업실 방문</a>
      <a href="room-store.html?id=${r.id}" class="${on === "store" ? "on" : ""}">한정 판매</a></nav>`;
  }
  function roomHeader(r) {
    const f = isFollowing(r.id);
    return `<div class="cover" style="background-image:url('${esc(r.cover_image_url)}')"></div>
      <div class="room-head"><div class="avatar" style="background-image:url('${esc(r.profile_image_url)}')"></div>
      <div style="flex:1;padding-bottom:6px"><h1 style="margin:0">${esc(r.name)}</h1><div class="muted">${esc(r.category)} · ${esc(r.region)}</div></div></div>
      <p style="margin:14px 8px 6px">${esc(r.intro)}</p>
      <div class="row between" style="padding:0 8px"><div class="stat"><span><b>${(r.follower_count + (f ? 1 : 0)).toLocaleString()}</b> 팔로워</span><span><b>${r.subscriber_count}</b> 콜렉터</span></div>
      <div class="row"><button class="btn ${f ? "" : "dark"}" id="followBtn">${f ? "팔로잉" : "팔로우"}</button>
      ${isCollector(r.id) ? `<span class="badge green">내가 콜렉터인 공간</span>` : `<a class="btn primary" href="subscribe.html?id=${r.id}">콜렉터 구독</a>`}</div></div>`;
  }
  function bindFollow(r) {
    const b = $("#followBtn"); if (!b) return;
    b.onclick = () => { const was = loggedIn(); requireLogin(`${r.name}의 공간을 팔로우하려면 로그인해 주세요`, () => {
      const i = S.follows.indexOf(r.id);
      if (!was && i >= 0) { toast("이미 팔로우하고 있는 공간이에요"); return PAGES[document.body.dataset.page](); }
      if (i >= 0) { S.follows.splice(i, 1); toast("팔로우를 취소했어요"); } else { S.follows.push(r.id); toast("팔로우했어요. 새 글과 회차 소식을 알려 드릴게요"); }
      save(); PAGES[document.body.dataset.page]();
    }); };
  }
  const notFound = (msg) => ($("main").innerHTML = `<div class="wrap empty"><h2>${esc(msg)}</h2><a class="btn" href="index.html">홈으로</a></div>`);
  const needLoginView = (title) => {
    $("main").innerHTML = `<div class="wrap empty"><h2>${esc(title)}</h2><p>로그인하면 내 팔로우·구독·예약을 볼 수 있어요.</p><button class="btn primary" id="lgn">로그인</button></div>`;
    $("#lgn").onclick = () => openLoginSheet("로그인하고 MY를 볼까요?", () => PAGES[document.body.dataset.page]());
  };

  /* ───────── 페이지별 화면 ───────── */
  const openRooms = () => D.rooms.filter((r) => r.status === "open");
  const PAGES = {
    /* 홈·탐색 (M-01 / W-01) */
    home() {
      const cats = [...new Set(openRooms().map((r) => r.category))];
      const upcoming = D.experience_slots.filter((s) => d(s.start_at) > NOW).sort((a, b) => d(a.start_at) - d(b.start_at)).slice(0, 4);
      const following = openRooms().filter((r) => isFollowing(r.id));
      $("main").innerHTML = `<div class="wrap">
        <section class="hero"><svg class="roads" viewBox="0 0 300 220" fill="none" stroke-linecap="round" stroke-width="22"><path d="M0 170 C90 160 170 90 300 40" stroke="#FF5A36"/><path d="M20 20 C110 60 180 140 290 210" stroke="#FFB31A"/><path d="M150 0 V220" stroke="#246B4B"/><path d="M0 100 H300" stroke="#F9F6F1" stroke-width="10"/></svg>
          <span class="badge">서울 화가 작업실 ${openRooms().length}곳</span><h1 style="margin-top:12px">취향으로 들어가는 길목, 나들목</h1>
          <p>좋아하는 작가의 공간을 팔로우하고, 작업실 문이 열리는 날 직접 찾아가 보세요. 로그인 없이 모든 공간과 글을 둘러볼 수 있어요.</p>
          <div class="row" style="margin-top:16px"><a class="btn primary" href="search.html">작업실 둘러보기</a><a class="btn" style="background:transparent;color:#fff;border-color:rgba(255,255,255,.4)" href="about.html">콜렉터가 뭔가요?</a></div></section>
        <section class="section"><div class="row">${cats.map((c) => `<a class="chip" href="search.html?cat=${encodeURIComponent(c)}">${esc(c)}</a>`).join("")}</div></section>
        ${following.length ? `<section class="section"><div class="section-head"><h2>내가 팔로우한 공간</h2><a href="my-rooms.html">모두 보기</a></div><div class="grid rooms">${following.slice(0, 4).map(roomCard).join("")}</div></section>` : ""}
        <section class="section"><div class="section-head"><h2>곧 열리는 작업실</h2><a href="search.html">더 보기</a></div>
          <div class="grid two">${upcoming.map((s) => `<div class="card pad">${slotRow(s, roomOfSlot(s).id, true)}</div>`).join("")}</div></section>
        <section class="section"><div class="section-head"><h2>추천 공간</h2><a href="search.html">전체 ${openRooms().length}곳</a></div>
          <div class="grid rooms">${openRooms().slice(0, 8).map(roomCard).join("")}</div></section>
        <section class="section"><div class="section-head"><h2>곧 열리는 공간</h2><span class="muted small">와이너리·브랜드는 다음 단계에 열어요</span></div>
          <div class="grid rooms">${D.rooms.filter((r) => r.status === "coming_soon").map(roomCard).join("")}</div></section></div>`;
    },

    /* 검색 */
    search() {
      const q = (qs("q") || "").trim(); const cat = qs("cat") || "";
      const cats = [...new Set(openRooms().map((r) => r.category))];
      const res = D.rooms.filter((r) => (!cat || r.category === cat) && (!q || [r.name, r.category, r.region, r.intro, ...(r.tags || [])].join(" ").includes(q)));
      $("main").innerHTML = `<div class="wrap"><h1 style="margin-top:28px">탐색</h1>
        <form class="row" style="margin:12px 0" action="search.html"><input class="in" name="q" value="${esc(q)}" placeholder="작가, 동네, 분위기로 찾기 (예: 성수, 수채화, 빛)" style="flex:1"><button class="btn primary">검색</button></form>
        <div class="row"><a class="chip ${cat ? "" : "on"}" href="search.html${q ? "?q=" + encodeURIComponent(q) : ""}">전체</a>${cats.map((c) => `<a class="chip ${c === cat ? "on" : ""}" href="search.html?cat=${encodeURIComponent(c)}${q ? "&q=" + encodeURIComponent(q) : ""}">${esc(c)}</a>`).join("")}</div>
        <p class="muted small" style="margin-top:14px">${res.length}곳</p>
        ${res.length ? `<div class="grid rooms">${res.map(roomCard).join("")}</div>` : `<div class="empty">찾는 공간이 없어요. 다른 말로 찾아보세요.</div>`}</div>`;
    },

    /* 공간 상세 · 피드 (M-02 / W-02) */
    room() {
      const r = room(qs("id") || "a01"); if (!r) return notFound("공간을 찾을 수 없어요");
      document.title = `${r.name} · 나들목`;
      if (r.status === "coming_soon") {
        $("main").innerHTML = `<div class="wrap">${roomHeader(r)}<div class="empty"><span class="badge gray">준비 중</span><p style="margin-top:10px">${esc(r.story || "곧 열려요.")}</p><p class="small">팔로우해 두면 문이 열릴 때 알려 드려요.</p></div></div>`;
        return bindFollow(r);
      }
      const posts = postsOf(r.id);
      const next = slotsOf(r.id).filter((s) => d(s.start_at) > NOW).slice(0, 3);
      $("main").innerHTML = `<div class="wrap">${roomHeader(r)}
        <div class="room-layout"><div>${roomTabs(r, "feed")}
          <div class="card pad" style="margin-bottom:16px"><h3>작업 이야기</h3><p class="muted" style="margin:0">${esc(r.story)}</p><div class="row" style="margin-top:10px">${(r.tags || []).map((t) => `<span class="chip" style="cursor:default">#${esc(t)}</span>`).join("")}</div></div>
          <div class="stack">${posts.map((p) => postCard(p)).join("") || `<div class="empty">아직 글이 없어요.</div>`}</div></div>
        <aside class="stack">${collectorCard(r)}
          <div class="card pad"><div class="section-head" style="margin:0"><h3>다가오는 방문</h3><a href="room-experiences.html?id=${r.id}">전체</a></div>${next.map((s) => slotRow(s, r.id)).join("") || `<p class="muted">열린 회차가 없어요.</p>`}</div></aside></div></div>`;
      bindFollow(r); bindLikes();
    },

    /* 공간 · 작업실 방문 회차 */
    roomExperiences() {
      const r = room(qs("id") || "a01"); if (!r) return notFound("공간을 찾을 수 없어요");
      const e = expOf(r.id); const sl = slotsOf(r.id);
      const booked = S.bookings.some((b) => b.status !== "canceled" && sl.some((s) => s.id === b.slot_id));
      $("main").innerHTML = `<div class="wrap">${roomHeader(r)}<div class="room-layout"><div>${roomTabs(r, "exp")}
        ${e ? `<div class="card pad"><h2>${esc(e.title)}</h2><p class="muted">${esc(e.area)} · ${e.duration_min}분 · 1인 + 동반 1인</p><p>${esc(e.description)}</p>
          <p class="small"><b>정확한 주소</b> ${booked ? esc(e.address_private) : "예약이 확정되면 문자로 알려 드려요 (지금은 동 단위만 공개)"}</p>
          <p class="small"><b>취소 규정</b> ${esc(e.cancel_policy)}</p></div>
          <div class="card pad" style="margin-top:16px"><h3>회차 ${sl.length}개</h3>${sl.map((s) => slotRow(s, r.id)).join("")}</div>
          <p class="notice" style="margin-top:12px">콜렉터는 회차가 열리면 3일 먼저 예약하고, 분기마다 한 번 무료로 방문해요. 남은 자리는 메이트가 정가로 예약할 수 있어요.</p>` : `<div class="empty">체험이 아직 없어요.</div>`}</div>
        <aside>${collectorCard(r)}</aside></div></div>`;
      bindFollow(r);
    },

    /* 공간 · 한정 판매 (2단계 기능 미리보기) */
    roomStore() {
      const r = room(qs("id") || "a01"); if (!r) return notFound("공간을 찾을 수 없어요");
      const items = D.products.filter((p) => p.room_id === r.id);
      const state = (p) => {
        const start = d(p.sale_start_at); const pub = new Date(start.getTime() + 3 * 864e5);
        if (p.min_tier_level === 0) return NOW >= start ? { ok: true, t: "판매 중" } : { ok: false, t: `${fmt(p.sale_start_at)} 판매 시작` };
        if (NOW < start) return { ok: false, t: `콜렉터 우선 구매 ${fmt(p.sale_start_at)} · 일반 ${fmt(pub.toISOString())}` };
        if (NOW < pub) return isCollector(r.id) ? { ok: true, t: "콜렉터 우선 구매 중" } : { ok: false, t: `일반 판매 ${fmt(pub.toISOString())}` };
        return { ok: true, t: "판매 중" };
      };
      $("main").innerHTML = `<div class="wrap">${roomHeader(r)}<div class="room-layout"><div>${roomTabs(r, "store")}
        <p class="notice">한정 판매는 2단계(커머스) 기능이에요. 데모에서는 화면과 우선 구매 규칙만 보여 드려요.</p>
        ${items.length ? `<div class="grid two" style="margin-top:14px">${items.map((p) => { const s = state(p); const ordered = S.orders.includes(p.id); return `<div class="card"><img src="${esc(p.image_url)}" alt="" style="aspect-ratio:1;object-fit:cover;width:100%;background:#E9E4DA"><div class="body" style="padding:14px"><h3>${esc(p.title)}</h3><div class="row between"><b>${won(p.price)}</b><span class="small muted">재고 ${p.stock}</span></div><p class="small"><span class="badge ${s.ok ? "coral" : ""}">${esc(s.t)}</span></p><button class="btn block ${s.ok && !ordered ? "primary" : ""}" data-buy="${p.id}" ${s.ok && !ordered ? "" : "disabled"}>${ordered ? "주문 접수됨(예시)" : "구매하기"}</button></div></div>`; }).join("")}</div>` : `<div class="empty">아직 판매하는 작품이 없어요.</div>`}</div>
        <aside>${collectorCard(r)}</aside></div></div>`;
      bindFollow(r);
      document.querySelectorAll("[data-buy]").forEach((b) => (b.onclick = () => requireLogin("구매하려면 로그인해 주세요", () => { S.orders.push(b.dataset.buy); save(); toast("주문을 접수했어요 (시연, 결제 없음)"); PAGES.roomStore(); })));
    },

    /* 게시물 상세 + 댓글 */
    post() {
      const p = allPosts().find((x) => x.id === qs("id")); if (!p) return notFound("글을 찾을 수 없어요");
      const list = D.comments.filter((c) => c.post_id === p.id).map((c) => ({ n: userName(c.user_id), c: c.content, h: c.is_host_reply, at: c.created_at }))
        .concat(S.comments.filter((c) => c.post_id === p.id).map((c) => ({ n: c.nickname, c: c.content, h: false, at: c.created_at })));
      $("main").innerHTML = `<div class="wrap" style="max-width:720px"><p style="margin-top:20px"><a class="muted" href="room.html?id=${p.room_id}">← ${esc(room(p.room_id).name)}의 공간으로</a></p>${postCard(p, true)}
        <div class="card pad" style="margin-top:14px"><h3>댓글 ${list.length}</h3>${list.map((c) => `<div class="comment ${c.h ? "host" : ""}"><b>${esc(c.n)}</b>${c.h ? ` <span class="badge green">작가</span>` : ""} <span class="muted small">${fmt(c.at, false)}</span><br>${esc(c.c)}</div>`).join("")}
        <form id="cf" class="row" style="margin-top:12px"><input class="in" id="ci" maxlength="500" placeholder="${loggedIn() ? "따뜻한 한마디를 남겨 주세요" : "로그인하고 댓글 남기기"}" style="flex:1"><button class="btn primary">등록</button></form></div></div>`;
      bindLikes();
      $("#cf").onsubmit = (e) => { e.preventDefault(); const v = $("#ci").value.trim(); requireLogin("댓글을 남기려면 로그인해 주세요", () => { if (!v) return PAGES.post(); S.comments.push({ post_id: p.id, nickname: S.user.nickname, content: v, created_at: new Date().toISOString() }); save(); PAGES.post(); }); };
    },

    /* 서비스 소개 */
    about() {
      $("main").innerHTML = `<div class="wrap" style="max-width:860px"><h1 style="margin-top:28px">나들목은 이런 곳이에요</h1>
        <p class="muted">작가, 장소, 브랜드마다 "공간"을 열고, 무료 팔로우에서 콜렉터 구독, 작업실 방문, 한정 판매까지 한 흐름으로 이어요. 첫 시작은 서울 화가 작업실이에요.</p>
        <div class="grid two section"><div class="card pad"><span class="badge gray">메이트 · 무료</span><h2 style="margin-top:10px">둘러보고 팔로우</h2><ul class="benefits"><li>로그인 없이 모든 공간, 글, 영상 보기</li><li>로그인하면 팔로우·좋아요·댓글·알림</li><li>공개 회차를 정가로 예약</li></ul></div>
          <div class="card pad collector-card"><span class="badge green">콜렉터 · 월 19,000원</span><h2 style="margin-top:10px">좋아하는 공간에 한 걸음 더</h2><ul class="benefits"><li>방문권: 회차가 열리면 3일 먼저 예약</li><li>분기 1회 작업실 무료 방문</li><li>신작·경매 우선권</li></ul><p class="small muted">공간마다 따로 구독해요. 정원 30명(제안), 연간 190,000원(제안).</p></div></div>
        <section class="section"><h2>이렇게 이용해요</h2><div class="table-wrap"><table class="t"><tr><th>단계</th><th>하는 일</th></tr>
          <tr><td>1. 발견</td><td>홈과 탐색에서 동네, 분야, 분위기로 공간을 찾아요.</td></tr><tr><td>2. 팔로우</td><td>마음에 드는 공간을 팔로우하면 새 글과 회차 소식을 받아요.</td></tr>
          <tr><td>3. 콜렉터</td><td>더 가까워지고 싶은 공간은 콜렉터로 구독해요.</td></tr><tr><td>4. 방문</td><td>작업실 문이 열리는 날 직접 찾아가요. 주소는 예약 확정 후 알려 드려요.</td></tr></table></div></section>
        <section class="section"><h2>약속</h2><ul><li>로그인 벽이 없어요. 행동할 때만 로그인해요.</li><li>해지는 결제와 같은 깊이에 있고, 해지해도 다음 결제일까지 혜택이 유지돼요.</li><li>정기결제 7일 전에 미리 알려 드려요.</li><li>작업실 정확한 주소와 연락처는 본인과 작가만 봐요.</li></ul></section></div>`;
    },

    /* 콜렉터 구독 · 결제 (M-03 / W-03) */
    subscribe() {
      const r = room(qs("id") || "a04"); if (!r) return notFound("공간을 찾을 수 없어요");
      const t = tierOf(r.id);
      if (isCollector(r.id)) { $("main").innerHTML = `<div class="wrap empty"><h2>이미 ${esc(r.name)}의 공간 콜렉터예요</h2><a class="btn" href="my-subscriptions.html">구독 관리</a></div>`; return; }
      let cycle = "monthly", pay = "kakaopay";
      const draw = () => {
        $("main").innerHTML = `<div class="wrap" style="max-width:760px"><p style="margin-top:20px"><a class="muted" href="room.html?id=${r.id}">← ${esc(r.name)}의 공간으로</a></p>
          <h1>${esc(r.name)}의 공간 콜렉터</h1><p class="muted">정원 ${r.subscriber_count}/${t.capacity} · 정원이 차면 대기 신청을 받아요(제안)</p>
          <div class="table-wrap" style="margin:16px 0"><table class="t"><tr><th></th><th>메이트 (무료)</th><th>콜렉터 (월 19,000원)</th></tr>
            <tr><td>글·영상 보기</td><td>모두</td><td>모두</td></tr><tr><td>팔로우·댓글·알림</td><td>로그인 후</td><td>가능</td></tr>
            <tr><td>작업실 방문 예약</td><td>공개 회차 정가</td><td><b>3일 먼저 예약</b></td></tr><tr><td>무료 방문</td><td>없음</td><td><b>분기 1회</b></td></tr><tr><td>신작·경매</td><td>일반 판매 후</td><td><b>우선권</b></td></tr></table></div>
          <h3>결제 주기</h3>
          <div class="opt ${cycle === "monthly" ? "on" : ""}" data-c="monthly"><b>월간</b> ${won(t.price_monthly)} / 월</div>
          <div class="opt ${cycle === "yearly" ? "on" : ""}" data-c="yearly"><b>연간</b> ${won(t.price_yearly)} / 년 <span class="badge green">2개월 무료(제안)</span></div>
          <h3 style="margin-top:16px">결제 수단</h3>
          ${[["kakaopay", "카카오페이"], ["tosspay", "토스페이"], ["card", "신용·체크카드"]].map(([k, n]) => `<div class="opt ${pay === k ? "on" : ""}" data-p="${k}">${n}</div>`).join("")}
          <div class="notice" style="margin:16px 0">매${cycle === "monthly" ? "월" : "년"} 자동 결제되고, 결제 7일 전에 알려 드려요. 언제든 MY &gt; 구독 관리에서 해지할 수 있고, 해지해도 다음 결제일까지 혜택이 유지돼요.</div>
          <label class="row small"><input type="checkbox" id="agree"> 정기결제와 해지 안내를 확인했어요 (필수)</label>
          <button class="btn primary block" id="payBtn" style="margin-top:14px">${won(cycle === "monthly" ? t.price_monthly : t.price_yearly)} 결제하고 콜렉터 되기</button>
          <p class="small muted" style="text-align:center;margin-top:8px">시연용이라 실제 결제는 일어나지 않아요.</p></div>`;
        document.querySelectorAll("[data-c]").forEach((o) => (o.onclick = () => { cycle = o.dataset.c; draw(); }));
        document.querySelectorAll("[data-p]").forEach((o) => (o.onclick = () => { pay = o.dataset.p; draw(); }));
        $("#payBtn").onclick = () => {
          if (!$("#agree").checked) return toast("정기결제 안내 확인에 체크해 주세요");
          requireLogin("콜렉터로 구독하려면 로그인해 주세요", () => {
            if (isCollector(r.id)) return (location.href = `room.html?id=${r.id}`);
            const next = new Date(NOW); cycle === "monthly" ? next.setMonth(next.getMonth() + 1) : next.setFullYear(next.getFullYear() + 1);
            const sub = { id: "sub-" + Date.now(), user_id: S.user.id, room_id: r.id, tier_id: t.id, billing_cycle: cycle, status: "active", started_at: NOW.toISOString(), next_billing_at: next.toISOString(), pay, _new: true };
            S.subs.push(sub);
            S.passes.push({ id: "vp-" + Date.now(), subscription_id: sub.id, user_id: S.user.id, room_id: r.id, quarter: quarterOf(NOW.toISOString()), used_booking_id: null });
            if (!S.follows.includes(r.id)) S.follows.push(r.id);
            save(); toast(`${r.name}의 공간 콜렉터가 됐어요`); setTimeout(() => (location.href = `room.html?id=${r.id}`), 900);
          });
        };
      };
      draw();
    },

    /* 방문 예약 (M-04 / W-04) */
    book() {
      const slot = byId(D.experience_slots, qs("slot")); if (!slot) return notFound("회차를 찾을 수 없어요");
      const r = roomOfSlot(slot); const e = byId(D.experiences, slot.experience_id);
      let head = 1, usePass = false;
      const draw = () => {
        const st = slotState(slot, r.id);
        const q = quarterOf(slot.start_at);
        const pass = S.passes.find((p) => p.room_id === r.id && !p.used_booking_id && (p.quarter === q || p.quarter === quarterOf(NOW.toISOString())));
        if (!pass) usePass = false;
        const amount = usePass ? slot.price * (head - 1) : slot.price * head;
        $("main").innerHTML = `<div class="wrap" style="max-width:760px"><p style="margin-top:20px"><a class="muted" href="room-experiences.html?id=${r.id}">← 회차 목록</a></p>
          <h1>${esc(e.title)}</h1><p class="muted">${esc(e.area)} · ${slot.duration_min}분</p>
          <div class="card pad"><div class="row between"><div><b>${fmt(slot.start_at)}</b><br><span class="small muted">남은 자리 ${st.left}/${slot.capacity}</span></div><span class="badge ${st.badge}">${esc(st.label)}</span></div></div>
          ${!st.ok ? `<div class="notice" style="margin-top:14px">${st.collectorOnly ? `지금은 콜렉터 먼저 예약 기간이에요. <a href="subscribe.html?id=${r.id}"><b>콜렉터 구독</b></a>하면 바로 예약할 수 있어요.` : "지금은 예약할 수 없는 회차예요."}</div>` : `
          <label class="f">인원 (1인 + 동반 1인까지)</label><div class="row">${[1, 2].map((n) => `<div class="opt ${head === n ? "on" : ""}" data-h="${n}" style="margin:0">${n}명</div>`).join("")}</div>
          ${pass ? `<label class="opt ${usePass ? "on" : ""}" style="margin-top:12px"><input type="checkbox" id="passChk" ${usePass ? "checked" : ""}> 콜렉터 무료 방문권 쓰기 (${esc(pass.quarter)}, 1인 무료)</label>` : isCollector(r.id) ? `<p class="small muted" style="margin-top:10px">이번 분기 무료 방문권은 이미 썼어요.</p>` : ""}
          <label class="f">연락처 (주소 안내 문자용, 본인과 작가만 봐요)</label><input class="in" id="phone" placeholder="010-0000-0000" value="010-0000-0000">
          <div class="notice" style="margin-top:14px">${esc(e.cancel_policy)}. 결제 창에서 10분 동안 자리를 잡아 둬요.</div>
          <div class="row between" style="margin-top:16px"><span>결제 금액</span><b style="font-size:20px">${won(amount)}</b></div>
          <button class="btn primary block" id="bk" style="margin-top:12px">${amount ? won(amount) + " 결제하고 예약" : "무료로 예약하기"}</button>
          <p class="small muted" style="text-align:center;margin-top:8px">시연용이라 실제 결제는 일어나지 않아요.</p>`}</div>`;
        document.querySelectorAll("[data-h]").forEach((o) => (o.onclick = () => { head = +o.dataset.h; if (head > st.left) { head = st.left; toast("남은 자리가 부족해요"); } draw(); }));
        const pc = $("#passChk"); if (pc) pc.onchange = () => { usePass = pc.checked; draw(); };
        const bk = $("#bk"); if (bk) bk.onclick = () => requireLogin("예약하려면 로그인해 주세요", () => {
          const st2 = slotState(slot, r.id);
          if (!st2.ok) return draw();
          if (S.bookings.find((b) => b.slot_id === slot.id && b.status !== "canceled")) return (location.href = "my-bookings.html");
          if (head > st2.left) return toast("남은 자리가 부족해요");
          const id = "b-" + Date.now();
          const p2 = usePass ? S.passes.find((p) => p.room_id === r.id && !p.used_booking_id) : null;
          if (p2) p2.used_booking_id = id;
          S.bookings.push({ id, slot_id: slot.id, user_id: S.user.id, headcount: head, amount, phone: $("#phone").value, status: "confirmed", qr_code: "NDM-" + id.slice(-6).toUpperCase(), created_at: new Date().toISOString(), visit_pass_id: p2 ? p2.id : null });
          S.slotDelta[slot.id] = (S.slotDelta[slot.id] || 0) + head;
          save(); toast("예약이 확정됐어요"); setTimeout(() => (location.href = "my-bookings.html"), 800);
        });
      };
      draw();
    },

    /* MY (M-05) */
    my() {
      if (!loggedIn()) return needLoginView("MY");
      const subs = S.subs.filter((s) => s.status !== "ended");
      const next = S.bookings.filter((b) => b.status === "confirmed").map((b) => ({ b, s: byId(D.experience_slots, b.slot_id) })).filter((x) => x.s).sort((a, b) => d(a.s.start_at) - d(b.s.start_at))[0];
      const notes = D.notifications.filter((n) => n.user_id === S.user.id);
      $("main").innerHTML = `<div class="wrap"><div class="row between" style="margin-top:28px"><div><h1 style="margin:0">${esc(S.user.nickname)}님</h1><span class="muted small">메이트${subs.length ? ` · ${subs.length}개 공간 콜렉터` : ""} · ${esc(S.user.provider)} 로그인</span></div><button class="btn sm" id="lo">로그아웃</button></div>
        <div class="grid two section">
          <div class="card pad"><div class="section-head" style="margin:0"><h3>다음 방문</h3><a href="my-bookings.html">예약 내역</a></div>
            ${next ? `<div class="row" style="gap:18px">${qrHtml(next.b.qr_code)}<div><b>${esc(roomOfSlot(next.s).name)} 작업실</b><br>${fmt(next.s.start_at)}<br><span class="small muted">${next.b.headcount}명 · ${next.b.visit_pass_id ? "무료 방문권" : won(next.b.amount)}</span><br><span class="badge green">예약 확정</span></div></div>` : `<p class="muted">예정된 방문이 없어요.</p>`}</div>
          <div class="card pad"><div class="section-head" style="margin:0"><h3>알림</h3></div>${notes.map((n) => `<div class="comment">${n.read ? "" : `<span class="badge coral">새</span> `}${esc(n.title)}<br><span class="small muted">${fmt(n.created_at)}</span></div>`).join("") || `<p class="muted">새 알림이 없어요.</p>`}</div></div>
        <div class="grid two"><a class="card pad" href="my-subscriptions.html"><h3>구독 관리</h3><p class="muted" style="margin:0">콜렉터 ${subs.length}개 공간 · 다음 결제일, 해지</p></a>
          <a class="card pad" href="my-rooms.html"><h3>내 공간</h3><p class="muted" style="margin:0">팔로우 ${S.follows.length}곳</p></a></div></div>`;
      $("#lo").onclick = logout;
    },
    myRooms() {
      if (!loggedIn()) return needLoginView("내 공간");
      const rs = S.follows.map(room).filter(Boolean);
      $("main").innerHTML = `<div class="wrap"><h1 style="margin-top:28px">내 공간</h1><p class="muted">팔로우한 공간 ${rs.length}곳</p>${rs.length ? `<div class="grid rooms">${rs.map(roomCard).join("")}</div>` : `<div class="empty">아직 팔로우한 공간이 없어요. <a href="search.html"><b>둘러보기</b></a></div>`}</div>`;
    },
    myBookings() {
      if (!loggedIn()) return needLoginView("예약 내역");
      const list = S.bookings.map((b) => ({ b, s: byId(D.experience_slots, b.slot_id) })).filter((x) => x.s).sort((a, b) => d(a.s.start_at) - d(b.s.start_at));
      $("main").innerHTML = `<div class="wrap" style="max-width:820px"><h1 style="margin-top:28px">예약 내역</h1>
        ${list.map(({ b, s }) => { const r = roomOfSlot(s); const e = byId(D.experiences, s.experience_id); return `<div class="card pad" style="margin-bottom:14px"><div class="row" style="gap:20px;align-items:flex-start">${b.status === "confirmed" ? qrHtml(b.qr_code) : ""}<div style="flex:1">
          <div class="row between"><b>${esc(e.title)}</b><span class="badge ${b.status === "confirmed" ? "green" : "gray"}">${b.status === "confirmed" ? "예약 확정" : "취소됨"}</span></div>
          <p style="margin:6px 0">${fmt(s.start_at)} · ${s.duration_min}분 · ${b.headcount}명</p>
          <p class="small muted" style="margin:0">결제 ${b.visit_pass_id ? "무료 방문권 사용" + (b.amount ? ` + ${won(b.amount)}` : "") : won(b.amount)} · 입장 코드 ${esc(b.qr_code)}</p>
          ${b.status === "confirmed" ? `<p class="small" style="margin:6px 0 0"><b>주소</b> ${esc(e.address_private)}</p><button class="btn sm" style="margin-top:10px" data-cancel="${b.id}">예약 취소</button>` : ""}
          <a class="small muted" href="room.html?id=${r.id}" style="display:block;margin-top:8px">${esc(r.name)}의 공간 보기 →</a></div></div></div>`; }).join("") || `<div class="empty">예약 내역이 없어요.</div>`}</div>`;
      document.querySelectorAll("[data-cancel]").forEach((btn) => (btn.onclick = () => {
        const b = S.bookings.find((x) => x.id === btn.dataset.cancel); b.status = "canceled";
        S.slotDelta[b.slot_id] = (S.slotDelta[b.slot_id] || 0) - b.headcount;
        const p = S.passes.find((x) => x.used_booking_id === b.id); if (p) p.used_booking_id = null;
        save(); toast("예약을 취소했어요"); PAGES.myBookings();
      }));
    },
    mySubscriptions() {
      if (!loggedIn()) return needLoginView("구독 관리");
      $("main").innerHTML = `<div class="wrap" style="max-width:820px"><h1 style="margin-top:28px">구독 관리</h1>
        ${S.subs.map((s) => { const r = room(s.room_id); const t = tierOf(s.room_id); const pass = S.passes.find((p) => p.subscription_id === s.id); return `<div class="card pad" style="margin-bottom:14px">
          <div class="row between"><h3 style="margin:0">${esc(r.name)}의 공간 콜렉터</h3><span class="badge ${s.status === "active" ? "green" : "gray"}">${s.status === "active" ? "구독 중" : "해지 예약"}</span></div>
          <p style="margin:8px 0">${s.billing_cycle === "monthly" ? `월 ${won(t.price_monthly)}` : `연 ${won(t.price_yearly)}`} · 시작 ${fmt(s.started_at, false)}</p>
          <p class="small muted">${s.status === "active" ? `다음 결제 ${fmt(s.next_billing_at, false)} (7일 전에 알려 드려요)` : `${fmt(s.next_billing_at, false)}까지 콜렉터 혜택이 유지되고, 그 뒤 메이트로 돌아가요`}</p>
          ${pass ? `<p class="small">무료 방문권 ${esc(pass.quarter)}: ${pass.used_booking_id ? "사용함" : "<b>사용 가능</b>"}</p>` : ""}
          <div class="row">${s.status === "active" ? `<button class="btn sm" data-cancel="${s.id}">해지하기</button>` : `<button class="btn sm green" data-resume="${s.id}">해지 취소</button>`}<a class="btn sm" href="room.html?id=${r.id}">공간 보기</a></div></div>`; }).join("") || `<div class="empty">구독 중인 공간이 없어요. 좋아하는 공간에서 콜렉터를 시작해 보세요.</div>`}</div>`;
      document.querySelectorAll("[data-cancel]").forEach((b) => (b.onclick = () => { S.subs.find((s) => s.id === b.dataset.cancel).status = "canceled"; save(); toast("해지를 예약했어요. 다음 결제일까지 혜택이 유지돼요"); PAGES.mySubscriptions(); }));
      document.querySelectorAll("[data-resume]").forEach((b) => (b.onclick = () => { S.subs.find((s) => s.id === b.dataset.resume).status = "active"; save(); toast("구독을 이어 가요"); PAGES.mySubscriptions(); }));
    },

    /* 로그인 안내 (M-06) — 따로 들어와도 같은 시트를 보여 줘요 */
    login() {
      const back = qs("back") || "index.html";
      $("main").innerHTML = `<div class="wrap empty"><h1>나들목 로그인</h1><p>로그인 없이도 모두 볼 수 있어요. 팔로우·댓글·예약·구독할 때만 필요해요.</p><button class="btn primary" id="lg">간편 로그인 열기</button></div>`;
      const go = () => openLoginSheet("간편 로그인으로 메이트가 되어 보세요", () => (location.href = back));
      $("#lg").onclick = go; if (!loggedIn()) go(); else location.href = back;
    },

    /* 운영자 스튜디오 (W-05) */
    studio() {
      const rid = qs("id") || "a04"; const r = room(rid);
      const sl = slotsOf(rid); const t = tierOf(rid);
      const revenue = r.subscriber_count * t.price_monthly;
      const fee = Math.round(revenue * 0.12);
      const myPosts = S.posts.filter((p) => p.room_id === rid);
      $("main").innerHTML = `<div class="wrap"><div class="row between" style="margin-top:28px"><div><span class="badge navy">운영자 스튜디오</span><h1 style="margin-top:8px">${esc(r.name)}의 공간</h1></div>
        <select class="in" id="rsel" style="width:auto">${openRooms().map((x) => `<option value="${x.id}" ${x.id === rid ? "selected" : ""}>${esc(x.name)}</option>`).join("")}</select></div>
        <div class="grid rooms section">${[["팔로워", r.follower_count.toLocaleString()], ["콜렉터", `${r.subscriber_count} / ${t.capacity}`], ["이번 달 구독 매출(예상)", won(revenue)], ["정산 예정(수수료 12% 제외)", won(revenue - fee)]].map(([k, v]) => `<div class="card pad"><div class="muted small">${k}</div><div style="font-size:22px;font-weight:800">${v}</div></div>`).join("")}</div>
        <div class="grid two"><div class="card pad"><h3>새 글 쓰기</h3><textarea class="in" id="pc" placeholder="작업 이야기, 방문 일정 안내를 적어 주세요"></textarea>
          <div class="row" style="margin-top:10px"><select class="in" id="pt" style="width:auto"><option value="photo">작업 이야기</option><option value="schedule">방문 일정</option></select><button class="btn primary" id="pp">올리기</button></div>
          ${myPosts.length ? `<p class="small muted" style="margin-top:10px">이 브라우저에서 올린 글 ${myPosts.length}개 · <a href="room.html?id=${rid}"><b>공간에서 보기</b></a></p>` : ""}</div>
          <div class="card pad"><h3>콜렉터 설정</h3><p class="small">월 ${won(t.price_monthly)} · 정원 ${t.capacity}명</p><ul class="benefits">${t.benefits.map((b) => `<li>${esc(b)}</li>`).join("")}</ul><p class="small muted">가격은 서비스 공통(월 19,000원), 정원과 혜택 문구는 작가가 조정해요(제안).</p></div></div>
        <section class="section"><h2>방문 회차</h2><div class="table-wrap"><table class="t"><tr><th>일시</th><th>예약</th><th>정가</th><th>콜렉터 오픈</th><th>일반 오픈</th></tr>
          ${sl.map((s) => `<tr><td>${fmt(s.start_at)}</td><td>${bookedCount(s)} / ${s.capacity}</td><td>${won(s.price)}</td><td>${fmt(s.early_open_at)}</td><td>${fmt(s.public_open_at)}</td></tr>`).join("")}</table></div>
          <p class="small muted">예약자 연락처와 작업실 주소는 운영자와 예약한 본인만 봐요.</p></section></div>`;
      $("#rsel").onchange = (e) => (location.href = `studio.html?id=${e.target.value}`);
      $("#pp").onclick = () => { const v = $("#pc").value.trim(); if (!v) return toast("내용을 적어 주세요"); S.posts.push({ id: "pl-" + Date.now(), room_id: rid, type: $("#pt").value, min_tier_level: 0, title: "", content: v, media: [], like_count: 0, comment_count: 0, created_at: NOW.toISOString() }); save(); toast("글을 올렸어요"); PAGES.studio(); };
    },

    /* 관리자 */
    admin() {
      const subsTotal = D.rooms.reduce((a, r) => a + (r.subscriber_count || 0), 0);
      $("main").innerHTML = `<div class="wrap"><span class="badge navy" style="margin-top:28px">관리자</span><h1 style="margin-top:8px">나들목 관리</h1>
        <div class="grid rooms section">${[["열린 공간", openRooms().length], ["준비 중인 공간", D.rooms.filter((r) => r.status === "coming_soon").length], ["전체 콜렉터(예시)", subsTotal], ["방문 회차", D.experience_slots.length]].map(([k, v]) => `<div class="card pad"><div class="muted small">${k}</div><div style="font-size:22px;font-weight:800">${v}</div></div>`).join("")}</div>
        <section class="section"><h2>공간 목록</h2><div class="table-wrap"><table class="t"><tr><th>공간</th><th>유형</th><th>분야·지역</th><th>팔로워</th><th>콜렉터</th><th>상태</th></tr>
          ${D.rooms.map((r) => `<tr><td><a href="room.html?id=${r.id}"><b>${esc(r.name)}</b></a></td><td>${{ artist: "아티스트", place: "장소", brand: "브랜드" }[r.type]}</td><td>${esc(r.category)} · ${esc(r.region)}</td><td>${r.follower_count}</td><td>${r.subscriber_count}</td><td><span class="badge ${r.status === "open" ? "green" : "gray"}">${r.status === "open" ? "운영 중" : "준비 중"}</span></td></tr>`).join("")}</table></div></section>
        <section class="section"><h2>결제 기록</h2><div class="table-wrap"><table class="t"><tr><th>ID</th><th>회원</th><th>대상</th><th>금액</th><th>결제사</th><th>상태</th></tr>
          ${D.payments.map((p) => `<tr><td>${p.id}</td><td>${esc(userName(p.user_id))}</td><td>${p.target_type}</td><td>${won(p.amount)}</td><td>${p.provider}</td><td>${p.status}</td></tr>`).join("")}</table></div></section>
        <section class="section"><h2>신고</h2>${D.reports.length ? "" : `<p class="muted">들어온 신고가 없어요.</p>`}</section></div>`;
    },
  };

  /* ───────── 시작 ───────── */
  document.addEventListener("DOMContentLoaded", () => {
    if (!D) { document.body.innerHTML = "<p style='padding:40px'>assets/js/data.js 를 찾을 수 없어요. 폴더 구조를 확인해 주세요.</p>"; return; }
    renderChrome();
    const page = document.body.dataset.page;
    (PAGES[page] || PAGES.home)();
  });
})();
