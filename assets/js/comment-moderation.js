/* 나들목 댓글 욕설·비방 차단 — 데모용 1단계 금칙어 필터
 * .claude/agents/comment-moderation.md 의 1단계(금칙어 목록)만 클라이언트에서 흉내낸 것입니다.
 * 2단계 AI 판정과 실제 서버 검사(브라우저 우회 방지)는 아직 없습니다. 실서비스 전환 때 반드시 서버 검사로 교체합니다.
 */
(function () {
  var BANNED_WORDS = [
    '시발', '씨발', '씨팔', '병신', '개새끼', '개새키', '지랄', '좆', '좃', '꺼져',
    '죽어라', '미친놈', '미친년', '병X', 'ㅅㅂ', 'ㅄ', 'ㅈㄹ', 'fuck', 'shit', 'bitch'
  ];

  function normalize(text) {
    return String(text || '')
      .toLowerCase()
      .replace(/[\s._\-*~!@#$%^&()+=[\]{}|\\:;"'<>,.?/0-9]/g, '');
  }

  window.NDM_MODERATE_COMMENT = function (text) {
    var normalized = normalize(text);
    for (var i = 0; i < BANNED_WORDS.length; i++) {
      var w = normalize(BANNED_WORDS[i]);
      if (w && normalized.indexOf(w) !== -1) {
        return { verdict: 'block', category: 'profanity', reason: '욕설·비방으로 보이는 표현이 있어요.' };
      }
    }
    return { verdict: 'pass', category: 'none', reason: '' };
  };
})();
