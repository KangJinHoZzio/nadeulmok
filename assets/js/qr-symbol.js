/* 나들목 심벌을 가운데 넣은 QR 그리기 (사이트 예약 내역·MY, 나들목 데모가 같이 씀)
 * - vendor/qrcode.js(qrcode-generator, MIT)로 진짜 QR을 만들고, 가운데 흰 상자 위에 나들목 심벌(네 색 매듭)을 얹습니다.
 * - 가려지는 칸이 있어도 읽히도록 오류 복원 단계는 가장 높은 H(약 30% 복원)로 만듭니다.
 *   발표자료 39장·사이트 주소 QR(docs/presentation/tools/make_qr.py)과 같은 방식입니다.
 * - 사용: window.ndmQR("NDM-ABC123", { cls: "qr qrs", label: "입장 QR (예시)" }) → <svg> 문자열.
 *   vendor/qrcode.js 를 못 불러왔으면 null 을 돌려주고, 부르는 쪽은 예전 그림으로 그립니다.
 */
(function () {
  "use strict";
  // 나들목 심벌(assets/images/logo-mark.svg)의 네 획. 원래 좌표계 65.5 35.5 129 129
  const LOGO = [
    ["M 121.51 57.57 L 114.44 50.50 A 24 24 0 0 0 80.50 84.44 L 121.51 125.46", "#FF5A36"],
    ["M 138.49 142.43 L 145.56 149.50 A 24 24 0 0 0 179.50 115.56 L 138.49 74.54", "#1A283C"],
    ["M 104.54 91.51 L 145.56 50.50 A 24 24 0 0 1 179.50 84.44 L 172.43 91.51", "#246B4B"],
    ["M 155.46 108.49 L 114.44 149.50 A 24 24 0 0 1 80.50 115.56 L 87.57 108.49", "#FFB31A"],
  ];
  const QUIET = 4;        // 바깥 흰 여백(칸). QR 규격 권장값
  const BOX_RATIO = 0.3;  // 가운데 흰 상자 한 변 = 전체 칸 수의 30% (넓이로는 약 9%)
  const MIN_TYPE = 3;     // 작은 QR에서 상자가 위치 표시 칸에 닿지 않도록 버전 3(29칸) 이상

  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));

  function make(text) {
    const qrcode = window.qrcode;
    if (typeof qrcode !== "function") return null;
    let q = qrcode(0, "H"); q.addData(String(text)); q.make();
    if ((q.getModuleCount() - 17) / 4 < MIN_TYPE) { q = qrcode(MIN_TYPE, "H"); q.addData(String(text)); q.make(); }
    return q;
  }

  function ndmQR(text, opt) {
    opt = opt || {};
    let q;
    try { q = make(text); } catch (e) { q = null; }
    if (!q) return null;
    const n = q.getModuleCount();
    const b = Math.round(n * BOX_RATIO) | 1;   // 홀수 칸으로 가운데 맞춤
    const s = (n - b) / 2;
    const inBox = (x, y) => x >= s && x < s + b && y >= s && y < s + b;
    let d = "";
    for (let y = 0; y < n; y++) {
      let x = 0;
      while (x < n) {
        if (q.isDark(y, x) && !inBox(x, y)) {
          const x0 = x;
          while (x < n && q.isDark(y, x) && !inBox(x, y)) x++;
          d += `M${x0} ${y}h${x - x0}v1h-${x - x0}z`;
        } else x++;
      }
    }
    const span = n + 2 * QUIET;
    const pad = 0.9;                 // 심벌과 흰 상자 사이 여백(칸)
    const k = (b - 2 * pad) / 129;   // 심벌 원래 크기 129 → 상자 안쪽 크기
    const tx = s + pad - 65.5 * k, ty = s + pad - 35.5 * k;
    const logo = LOGO.map(([p, c]) => `<path d="${p}" stroke="${c}" stroke-width="16" fill="none"/>`).join("");
    const color = opt.color || "#1A283C";
    return `<svg class="${esc(opt.cls || "qr")}" viewBox="-${QUIET} -${QUIET} ${span} ${span}" role="img" aria-label="${esc(opt.label || "QR 코드")}" shape-rendering="crispEdges">`
      + `<rect x="-${QUIET}" y="-${QUIET}" width="${span}" height="${span}" fill="#fff"/>`
      + `<path fill="${color}" d="${d}"/>`
      + `<rect x="${s}" y="${s}" width="${b}" height="${b}" rx="1.2" fill="#fff"/>`
      + `<g transform="translate(${tx.toFixed(3)} ${ty.toFixed(3)}) scale(${k.toFixed(5)})" shape-rendering="geometricPrecision">${logo}</g>`
      + `</svg>`;
  }

  window.ndmQR = ndmQR;
})();
