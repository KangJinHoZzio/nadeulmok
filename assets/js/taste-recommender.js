/* 작가 팔로우 취향 추천 (.claude/agents/follow-taste-recommender.md)
 * 질문 3개(장르·분위기·지역)로 규칙에 따라 공간을 추천합니다. AI를 부르지 않고, 고른 답은 저장하지 않습니다.
 * 팔로우는 app.js 의 window.NDM.follow 를 그대로 씁니다. */
(function () {
  "use strict";
  var MOODS = ["따뜻한", "차분한", "선명한", "여백 있는", "생활 속"];
  var ANY = "상관없어요";
  var LOG = "[취향 추천]";
  var BTN_ID = "taste-recommender-open";

  function esc(s) {
    return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }
  function uniq(list) { return list.filter(function (v, i) { return list.indexOf(v) === i; }); }

  /* 동작 전 검사: 하나라도 실패하면 버튼을 숨긴 채로 둡니다 */
  function check() {
    var fails = [];
    var N = window.NDM;
    if (!N || ["rooms", "posts", "isFollowing", "follow", "openSheet"].some(function (k) { return typeof N[k] !== "function"; })) {
      fails.push("app.js 의 window.NDM 도우미가 없어요");
      return fails;
    }
    if (!document.getElementById(BTN_ID)) fails.push("홈 화면에 #" + BTN_ID + " 버튼이 없어요");
    N.rooms().forEach(function (r) {
      ["genre_group", "area", "mood"].forEach(function (k) { if (!r[k] || (k === "mood" && !r[k].length)) fails.push(r.id + " 공간에 " + k + " 값이 없어요"); });
      (r.mood || []).forEach(function (m) { if (MOODS.indexOf(m) < 0) fails.push(r.id + " 공간의 mood 값 '" + m + "'은 허용 목록에 없어요"); });
    });
    return fails;
  }

  var state, sheetEl;

  function questions() {
    var rooms = window.NDM.rooms();
    return [
      { key: "genre", title: "어떤 장르가 좋아요?", hint: "여러 개 골라도 돼요", multi: true, max: 0, opts: uniq(rooms.map(function (r) { return r.genre_group; })) },
      { key: "mood", title: "어떤 분위기가 좋아요?", hint: "2개까지 골라요", multi: true, max: 2, opts: MOODS },
      { key: "area", title: "어느 동네가 편해요?", hint: "하나만 골라요", multi: false, max: 1, opts: uniq(rooms.map(function (r) { return r.area; })) },
    ];
  }

  function lastPostAt(rid) {
    var t = 0;
    window.NDM.posts().forEach(function (p) { if (p.room_id === rid) t = Math.max(t, new Date(p.created_at).getTime()); });
    return t;
  }
  function byRecent(a, b) {
    return lastPostAt(b.id) - lastPostAt(a.id) || b.follower_count - a.follower_count || (a.id < b.id ? -1 : 1);
  }

  function recommend() {
    var g = state.answers.genre.filter(function (v) { return v !== ANY; });
    var m = state.answers.mood.filter(function (v) { return v !== ANY; });
    var a = state.answers.area.filter(function (v) { return v !== ANY; });
    var rooms = window.NDM.rooms().slice();
    if (!g.length && !m.length && !a.length) {
      return { note: "취향을 정하지 않아서 최근 소식이 있는 공간을 보여드려요", list: rooms.sort(byRecent).slice(0, 3).map(function (r) { return { r: r, why: "" }; }) };
    }
    var scored = rooms.map(function (r) {
      var s = 0, why = [];
      if (g.indexOf(r.genre_group) >= 0) { s += 3; why.push("장르 " + r.genre_group); }
      var hit = r.mood.filter(function (x) { return m.indexOf(x) >= 0; });
      if (hit.length) { s += 2 * hit.length; why.push("분위기 " + hit.join("·")); }
      if (a.indexOf(r.area) >= 0) { s += 2; why.push("지역 " + r.area); }
      return { r: r, s: s, why: why.length ? "고른 취향과 맞아요: " + why.join(" · ") : "" };
    });
    var hits = scored.filter(function (x) { return x.s > 0; });
    if (!hits.length) {
      return { note: "딱 맞는 공간은 없었어요. 이런 곳은 어때요?", list: [{ r: rooms.sort(byRecent)[0], why: "" }] };
    }
    hits.sort(function (x, y) { return y.s - x.s || byRecent(x.r, y.r); });
    return { note: "", list: hits.slice(0, 3) };
  }

  function renderQuestion() {
    var qs = questions(), q = qs[state.step], picked = state.answers[q.key];
    var full = q.max > 1 && picked.length >= q.max;
    var opts = q.opts.concat([ANY]).map(function (o) {
      var on = picked.indexOf(o) >= 0;
      var off = !on && full && o !== ANY;
      return '<button type="button" class="chip" data-opt="' + esc(o) + '" aria-pressed="' + on + '"' + (off ? " disabled" : "") + ">" + esc(o) + "</button>";
    }).join("");
    var last = state.step === qs.length - 1;
    return '<p class="tr-step">' + (state.step + 1) + " / " + qs.length + "</p>" +
      "<h2>" + esc(q.title) + '</h2><p class="muted small" style="margin:0">' + esc(q.hint) + "</p>" +
      '<div class="tr-opts" role="group" aria-label="' + esc(q.title) + '">' + opts + "</div>" +
      '<div class="tr-nav">' +
      (state.step > 0 ? '<button type="button" class="btn" data-prev>이전</button>' : "<span></span>") +
      '<button type="button" class="btn dark" data-next' + (picked.length ? "" : " disabled") + ">" + (last ? "결과 보기" : "다음") + "</button></div>";
  }

  function renderResult() {
    var res = recommend(), N = window.NDM;
    var cards = res.list.map(function (x) {
      var r = x.r;
      var follow = N.isFollowing(r.id)
        ? '<span class="badge green">팔로우 중</span>'
        : '<button type="button" class="btn sm" data-follow="' + esc(r.id) + '">팔로우</button>';
      return '<div class="tr-card"><h3>' + esc(r.name) + '</h3><p class="muted small" style="margin:0">' + esc(r.category) + " · " + esc(r.region) + "</p>" +
        '<p class="small" style="margin:var(--sp-2) 0 0">' + esc(r.intro) + "</p>" +
        (x.why ? '<p class="tr-why">' + esc(x.why) + "</p>" : "") +
        '<div class="row"><a class="btn sm" href="room.html?id=' + encodeURIComponent(r.id) + '">공간 보기</a>' + follow + "</div></div>";
    }).join("");
    return "<h2>이런 공간을 추천해요</h2>" + (res.note ? '<p class="muted small" style="margin:0">' + esc(res.note) + "</p>" : "") + cards +
      '<div class="tr-nav"><button type="button" class="btn" data-restart>다시 고르기</button><button type="button" class="btn dark" data-close>닫기</button></div>';
  }

  function render(focusSel) {
    var body = sheetEl.querySelector(".tr-body");
    body.innerHTML = state.step < 3 ? renderQuestion() : renderResult();
    var f = body.querySelector(focusSel || "button:not([disabled]), a");
    if (f) f.focus();
  }

  function onClick(e) {
    var t = e.target.closest("button");
    if (!t || t.disabled) return;
    var qs = questions();
    if (t.hasAttribute("data-opt")) {
      var q = qs[state.step], v = t.getAttribute("data-opt"), list = state.answers[q.key];
      var i = list.indexOf(v);
      if (i >= 0) list.splice(i, 1);
      else if (v === ANY || !q.multi) state.answers[q.key] = [v];
      else { state.answers[q.key] = list.filter(function (x) { return x !== ANY; }).concat([v]); }
      render('[data-opt="' + v.replace(/"/g, '\\"') + '"]');
    } else if (t.hasAttribute("data-next")) { state.step++; render(); }
    else if (t.hasAttribute("data-prev")) { state.step--; render(); }
    else if (t.hasAttribute("data-restart")) { start(); render(); }
    else if (t.hasAttribute("data-follow")) {
      var rid = t.getAttribute("data-follow");
      window.NDM.follow(rid, function () { if (sheetEl.isConnected) render(); });
    }
  }

  function start() { state = { step: 0, answers: { genre: [], mood: [], area: [] } }; }

  function open() {
    start();
    window.NDM.openSheet("작가 팔로우 취향 추천", '<div class="tr-body"></div>', onClick, function () {
      var b = document.getElementById(BTN_ID);
      if (b) b.focus();
    });
    var sheets = document.querySelectorAll(".sheet");
    sheetEl = sheets[sheets.length - 1];
    sheetEl.id = "taste-recommender";
    render();
  }

  document.addEventListener("DOMContentLoaded", function () {
    var fails = check();
    if (fails.length) { fails.forEach(function (f) { console.info(LOG, f); }); return; }
    window.NDM_TASTE_READY = true;
    document.getElementById(BTN_ID).hidden = false;
    document.addEventListener("click", function (e) { if (e.target.closest("#" + BTN_ID)) open(); });
  });
})();
