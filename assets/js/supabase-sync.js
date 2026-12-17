/* 나들목 Supabase 연결: 내 활동을 DB에도 저장
 * - 화면은 지금처럼 이 브라우저의 localStorage(nadeulmok_state_v1)를 보고 그립니다.
 *   이 파일은 그 내용을 Supabase에 똑같이 저장만 합니다. 그래서 DB가 비었거나 닿지 않아도 사이트는 예전처럼 동작합니다.
 * - 로그인은 아직 시연용이라, 데모 로그인을 누르면 Supabase '익명 로그인'으로 브라우저마다 회원 한 명을 만듭니다.
 *   (Supabase 대시보드 Authentication > Sign In / Providers 에서 "Allow anonymous sign-ins"를 켜야 저장됩니다.)
 * - 저장하는 것: 팔로우, 좋아요, 댓글, 콜렉터 구독, 무료 방문권, 방문 예약(정원 확인은 DB 함수가 함), 주문 접수.
 *   운영자 글쓰기·자동완성 승인 대기·관리자 화면은 진짜 로그인과 권한이 생긴 뒤에 옮깁니다(지금은 이 브라우저에만).
 * - 이 파일은 app.js 가 불러옵니다. 공개 키(publishable)만 씁니다. 비밀 키는 절대 여기에 넣지 않습니다.
 */
(function () {
  "use strict";
  const SUPABASE_URL = "https://tzupulkphrbptsuyoqpj.supabase.co";
  const SUPABASE_KEY = "sb_publishable_lOagmz1II1AiCy2wC4dJ2w_00l82B1r";
  const STATE_KEY = "nadeulmok_state_v1"; // app.js 의 상태 저장 이름
  const LAST_KEY = "nadeulmok_sb_last";   // 마지막으로 DB에 보낸 내용 (같으면 다시 보내지 않음)
  const D = window.NDM_DATA || {};
  const has = (arr, id) => (arr || []).some((x) => x.id === id);

  let client = null;
  // 한 번 크게 실패하면(표 없음·익명 로그인 꺼짐) 10분 동안은 이 탭에서 다시 시도하지 않음
  const OFF_KEY = "nadeulmok_sb_off";
  let off = false;
  try { off = Date.now() - Number(sessionStorage.getItem(OFF_KEY) || 0) < 10 * 60 * 1000; } catch (e) {}
  const stop = () => { off = true; try { sessionStorage.setItem(OFF_KEY, String(Date.now())); } catch (e) {} };
  let queue = Promise.resolve();
  let timer = null;
  const note = (...a) => { try { console.info("[나들목 DB]", ...a); } catch (e) {} };
  const enqueue = (fn) => (queue = queue.then(fn).catch((e) => note("저장하지 못했어요:", (e && e.message) || e)));

  function sb() {
    if (off) return null;
    if (client) return client;
    if (!window.supabase || !window.supabase.createClient) { stop(); return null; }
    client = window.supabase.createClient(SUPABASE_URL, SUPABASE_KEY, {
      auth: { persistSession: true, autoRefreshToken: true, storageKey: "nadeulmok_sb_auth" },
    });
    return client;
  }
  // 표가 없거나(SQL 실행 전) 권한 문제면 이 화면에서는 멈춤
  function check(res, what) {
    if (!res || !res.error) return res;
    const e = res.error;
    if (["42P01", "42883", "PGRST205", "PGRST202", "42501"].includes(e.code)) { stop(); note(`${what}: DB 준비가 안 돼서 이 브라우저에만 저장해요 (${e.code})`); throw e; }
    note(`${what}:`, e.message);
    return res;
  }

  /* 로그인: 세션이 없으면 익명 회원을 만들고, 시연 계정(그림산책)의 팔로우·구독·예약을 복사 */
  async function ensureUser(st) {
    const c = sb(); if (!c) return null;
    const got = await c.auth.getSession();
    if (got.data && got.data.session) return got.data.session.user.id;
    const res = await c.auth.signInAnonymously({ options: { data: { nickname: (st.user && st.user.nickname) || "메이트" } } });
    if (res.error || !res.data.user) { stop(); note("익명 로그인을 쓸 수 없어 이 브라우저에만 저장해요:", res.error && res.error.message); return null; }
    check(await c.rpc("claim_demo_starter"), "시연 계정 불러오기");
    return res.data.user.id;
  }

  /* 팔로우·좋아요처럼 '있다/없다'만 있는 표: 모자라면 넣고, 남으면 지움 */
  async function syncSet(c, table, col, uid, wanted) {
    const res = check(await c.from(table).select(col).eq("user_id", uid), table);
    const have = new Set((res.data || []).map((r) => r[col]));
    const want = new Set(wanted);
    const add = [...want].filter((v) => !have.has(v)).map((v) => ({ user_id: uid, [col]: v }));
    const del = [...have].filter((v) => !want.has(v));
    if (add.length) check(await c.from(table).upsert(add, { onConflict: `user_id,${col}`, ignoreDuplicates: true }), table);
    if (del.length) check(await c.from(table).delete().eq("user_id", uid).in(col, del), table);
  }

  /* 지금 상태를 통째로 DB에 맞춤 (여러 번 해도 결과가 같음) */
  async function push(st) {
    const c = sb(); if (!c || !st.user) return;
    const uid = await ensureUser(st); if (!uid || off) return;
    const R = (id) => `${uid}:${id}`;
    const seedPost = (pid) => has(D.posts, pid); // 이 브라우저에서 쓴 글(pl-…)은 아직 DB에 없음

    await syncSet(c, "follows", "room_id", uid, (st.follows || []).filter((rid) => has(D.rooms, rid)));
    await syncSet(c, "likes", "post_id", uid, (st.likes || []).filter(seedPost));

    const subs = (st.subs || []).filter((s) => has(D.tiers, s.tier_id) && has(D.rooms, s.room_id));
    if (subs.length) check(await c.from("subscriptions").upsert(subs.map((s) => ({
      id: R(s.id), user_id: uid, room_id: s.room_id, tier_id: s.tier_id,
      billing_cycle: s.billing_cycle === "yearly" ? "yearly" : "monthly",
      status: s.status === "active" ? "active" : "canceled",
      started_at: s.started_at || null, next_billing_at: s.next_billing_at || null, billing_key_ref: "demo",
    })), { onConflict: "id" }), "subscriptions");

    const passes = (st.passes || []).filter((p) => subs.some((s) => s.id === p.subscription_id && s.room_id === p.room_id));
    if (passes.length) check(await c.from("visit_passes").upsert(passes.map((p) => ({
      id: R(p.id), subscription_id: R(p.subscription_id), user_id: uid, room_id: p.room_id, quarter: p.quarter || null, expires_at: p.expires_at || null,
    })), { onConflict: "id", ignoreDuplicates: true }), "visit_passes");

    // 예약은 정원을 확인하는 DB 함수로만 만들고 취소함
    const bookings = (st.bookings || []).filter((b) => has(D.experience_slots, b.slot_id));
    if (bookings.length) {
      const res = check(await c.from("bookings").select("id,status").eq("user_id", uid), "bookings");
      const remote = new Map((res.data || []).map((r) => [r.id, r.status]));
      for (const b of bookings) {
        const id = R(b.id), cur = remote.get(id);
        if (cur === undefined && b.status !== "canceled") {
          const pass = b.visit_pass_id && passes.some((p) => p.id === b.visit_pass_id) ? R(b.visit_pass_id) : null;
          check(await c.rpc("book_slot", { p_id: id, p_slot_id: b.slot_id, p_headcount: b.headcount || 1, p_amount: b.amount || 0,
            p_phone: b.phone || null, p_qr_code: b.qr_code || null, p_visit_pass_id: pass }), "예약");
        } else if (cur && cur !== "canceled" && b.status === "canceled") {
          check(await c.rpc("cancel_booking", { p_id: id }), "예약 취소");
        }
      }
    }

    const comments = (st.comments || []).filter((x) => seedPost(x.post_id) && x.content);
    if (comments.length) check(await c.from("comments").upsert(comments.map((x) => ({
      id: R(`c-${x.post_id}-${Date.parse(x.created_at) || 0}`), post_id: x.post_id, user_id: uid,
      content: x.content, is_host_reply: false, created_at: x.created_at || null,
    })), { onConflict: "id", ignoreDuplicates: true }), "comments");

    const orders = (st.orders || []).map((pid) => (D.products || []).find((p) => p.id === pid)).filter(Boolean);
    if (orders.length) check(await c.from("orders").upsert(orders.map((p) => ({
      id: R(`o-${p.id}`), user_id: uid, product_id: p.id, quantity: 1, amount: p.price, status: "requested",
    })), { onConflict: "id", ignoreDuplicates: true }), "orders");
  }

  // 화면 표시용 칸(_new, pay, slotDelta 등)을 빼고, DB에 보낼 내용만 비교
  const fingerprint = (st) => JSON.stringify([st.user && st.user.id, st.follows, st.likes, st.subs, st.passes,
    (st.bookings || []).map((b) => [b.id, b.status]), (st.comments || []).length, st.orders]);
  function run(st) {
    if (!st || !st.user || off) return;
    const fp = fingerprint(st);
    enqueue(async () => {
      if (off) return;
      await push(st);
      if (!off) { try { localStorage.setItem(LAST_KEY, fp); } catch (e) {} }
    });
  }

  window.NDM_SYNC = {
    /* app.js save() 뒤에 불림. 잇따른 클릭은 0.4초 모아서 한 번에 보냄 */
    changed(S) {
      if (off) return;
      const st = JSON.parse(JSON.stringify(S));
      clearTimeout(timer); timer = setTimeout(() => run(st), 400);
    },
    /* 데모 로그인 직전: 남아 있던 Supabase 세션이 있으면 닫아서 새 회원으로 시작 */
    login() { if (!off && sb()) enqueue(() => client.auth.signOut({ scope: "local" })); },
    /* 로그아웃·시연 초기화: 세션 닫기 (늦어도 1.5초 안에 끝냄) */
    logout() {
      try { localStorage.removeItem(LAST_KEY); } catch (e) {}
      if (off || !sb()) return Promise.resolve();
      clearTimeout(timer);
      const done = enqueue(() => client.auth.signOut({ scope: "local" }));
      return Promise.race([done, new Promise((r) => setTimeout(r, 1500))]);
    },
  };

  // 화면을 열었을 때 아직 DB에 안 보낸 활동이 있으면 보냄 (예: 저장 직후 페이지를 옮긴 경우)
  try {
    const st = JSON.parse(localStorage.getItem(STATE_KEY) || "{}");
    if (st.user && localStorage.getItem(LAST_KEY) !== fingerprint(st)) run(st);
  } catch (e) {}
})();
