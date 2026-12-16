/* 화풍 칩 줄 가로 넘기기 (모바일 웹)
 * - 칩이 화면보다 길면 손가락으로 좌우로 밀어 넘길 수 있습니다(스크롤바는 숨김).
 * - 넘길 쪽 끝을 흐리게 해서 "옆에 더 있다"는 걸 알려 줍니다.
 * - 마우스 쓰는 기기(PC 창을 좁혔을 때 등)에는 ‹ › 화살표가 나오고, 마우스로 끌어서도 넘길 수 있습니다.
 * - app.js 가 화면을 다시 그려도 자동으로 다시 붙습니다.
 */
(function () {
  var ICO_L = '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M15 6l-6 6 6 6"/></svg>';
  var ICO_R = '<svg class="ico" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M9 6l6 6-6 6"/></svg>';

  function update(row, wrap) {
    var max = row.scrollWidth - row.clientWidth;
    var canL = row.scrollLeft > 2;
    var canR = row.scrollLeft < max - 2;
    row.classList.toggle('fade-l', canL);
    row.classList.toggle('fade-r', canR);
    wrap.classList.toggle('can-l', canL);
    wrap.classList.toggle('can-r', canR);
  }

  function enhance(row) {
    if (row.dataset.scrollReady) return;
    row.dataset.scrollReady = '1';
    var wrap = document.createElement('div');
    wrap.className = 'chips-wrap';
    row.parentNode.insertBefore(wrap, row);
    wrap.appendChild(row);
    wrap.insertAdjacentHTML('beforeend',
      '<button type="button" class="chips-arrow l" aria-label="앞 화풍 보기">' + ICO_L + '</button>' +
      '<button type="button" class="chips-arrow r" aria-label="다음 화풍 보기">' + ICO_R + '</button>');
    var step = function () { return Math.max(120, row.clientWidth * 0.7); };
    wrap.querySelector('.chips-arrow.l').onclick = function () { row.scrollBy({ left: -step(), behavior: 'smooth' }); };
    wrap.querySelector('.chips-arrow.r').onclick = function () { row.scrollBy({ left: step(), behavior: 'smooth' }); };
    row.addEventListener('scroll', function () { update(row, wrap); }, { passive: true });
    window.addEventListener('resize', function () { update(row, wrap); });

    /* 마우스로 끌어서 넘기기. 끌었으면 칩 링크가 눌리지 않게 막습니다. */
    var down = false, moved = false, startX = 0, startLeft = 0;
    row.addEventListener('mousedown', function (e) {
      down = true; moved = false; startX = e.clientX; startLeft = row.scrollLeft;
    });
    window.addEventListener('mousemove', function (e) {
      if (!down) return;
      var dx = e.clientX - startX;
      if (Math.abs(dx) > 5) { moved = true; row.classList.add('dragging'); }
      if (moved) { row.scrollLeft = startLeft - dx; e.preventDefault(); }
    });
    window.addEventListener('mouseup', function () { down = false; row.classList.remove('dragging'); });
    row.addEventListener('click', function (e) { if (moved) { e.preventDefault(); e.stopPropagation(); moved = false; } }, true);
    row.addEventListener('dragstart', function (e) { e.preventDefault(); });

    /* 선택된 칩(.on)이 있으면 보이게 옮겨 둡니다. */
    var on = row.querySelector('.chip.on');
    if (on && on.offsetLeft + on.offsetWidth > row.clientWidth) row.scrollLeft = on.offsetLeft - 20;
    update(row, wrap);
  }

  function scan() { document.querySelectorAll('.chips').forEach(enhance); }
  var main = document.getElementById('main') || document.body;
  new MutationObserver(scan).observe(main, { childList: true, subtree: true });
  scan();
})();
