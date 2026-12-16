/* 나들목 글 자동완성 — 데모용 가짜 완성
 * .claude/agents/auto-complete-post.md 의 흐름(원문 보존 → ai_pending → 관리자 승인)만
 * 클라이언트에서 흉내낸 것입니다. 실제 claude-sonnet-5-5 호출은 반드시 서버 함수에서 하고,
 * API 키를 브라우저에 두지 않습니다. 이 파일은 그 서버 함수가 생기면 지웁니다.
 */
(function () {
  var CLOSERS = {
    photo: '\n\n오늘도 작업실에 들러 주셔서 고마워요. 다음 소식도 이어서 전할게요.',
    schedule: '\n\n방문을 기다리고 계신 분들은 예약 페이지에서 일정을 확인해 주세요.'
  };

  window.NDM_MOCK_COMPLETE = function (originalBody, type) {
    var closer = CLOSERS[type] || CLOSERS.photo;
    return String(originalBody || '').trim() + closer;
  };
})();
