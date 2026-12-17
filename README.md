# 나들목 (취향으로 들어가는 길목)

작가·장소·브랜드마다 "공간"을 열고, 무료 **메이트** 팔로우 → 월 19,000원 **콜렉터** 구독 → 작업실 방문·한정 판매로 이어지는 팬 구독 서비스의 프로젝트 폴더입니다. 첫 출시는 서울 화가 작업실 공간입니다.

> 만든 날: 2026-12-11. 12월 12일부터 GitHub 저장소가 원본입니다. 작가·가격·수치는 모두 시연용 예시이고, 결제는 실제로 일어나지 않습니다.

## 팀 공동 개발 (GitHub)

4명이 각자 Claude로 작업해 PR로 합칩니다. 처음이라면 아래 순서로 읽으세요.

1. [`CLAUDE.md`](CLAUDE.md): 모든 Claude가 따르는 규칙
2. [`docs/team-dev/팀원_시작안내.md`](docs/team-dev/팀원_시작안내.md): 준비와 매일 작업 순서, 시작 프롬프트
3. [`docs/team-dev/역할분담.md`](docs/team-dev/역할분담.md): 누가 어떤 파일을 고치는지
4. [`docs/team-dev/저장소_설정.md`](docs/team-dev/저장소_설정.md): 초대, main 보호, 배포 (Zio용)
5. [`docs/design-guide/디자인가이드.md`](docs/design-guide/디자인가이드.md): 화면을 만들 때 따르는 PC·모바일 디자인 규칙
6. [`docs/tutorial/index.html`](docs/tutorial/index.html): 나들목을 만든 과정을 따라 해 보는 자습서
7. [`docs/작업기록.md`](docs/작업기록.md): 지금까지 합친 PR을 날짜별로 정리한 작업 기록

**배포 사이트**: https://kangjinhozzio.github.io/nadeulmok (GitHub Pages, `main`에 합치면 자동 갱신. PR 미리보기 링크는 없음)

## 여는 방법

1. 배포 사이트 https://kangjinhozzio.github.io/nadeulmok 를 열거나, 내려받은 폴더의 **`index.html`** 을 더블클릭합니다. (크롬·엣지 권장)
2. 시작 화면에서 **나들목 사이트(PC·Mobile)** 또는 **나들목 데모**를 누릅니다.
3. 모바일 화면은 창 폭을 좁히거나, 크롬에서 `F12` → 기기 모양 아이콘(`Ctrl+Shift+M`)을 누르면 볼 수 있습니다.
4. 휴대폰에서는 아래 QR을 카메라로 찍으면 배포 사이트가 바로 열립니다.

<p><img src="assets/images/qr_nadeulmok-art.svg" width="180" alt="나들목 배포 사이트 QR 코드 (https://kangjinhozzio.github.io/nadeulmok/)"></p>

> QR 가운데에는 나들목 심벌이 들어 있고, 가려진 칸이 있어도 읽히도록 오류 복원 단계를 가장 높은 H로 만들었습니다. 그림 파일은 `assets/images/qr_nadeulmok-art.svg`, 만드는 스크립트는 `docs/presentation/tools/make_qr.py`입니다.

- 설치나 서버가 필요 없습니다. 작가 사진만 인터넷(picsum.photos)에서 불러오므로, 인터넷이 없으면 사진 자리가 빈 칸으로 보입니다.
- 로그인 버튼은 어느 것을 눌러도 시연 계정 **'그림산책'**(이하람의 공간 콜렉터)으로 들어갑니다.
- 팔로우·구독·예약·댓글은 **지금 쓰는 브라우저**에 저장되고, 화면도 이 기록으로 그립니다. 화면 맨 위 **'시연 초기화'**를 누르면 처음 상태로 돌아갑니다.
- 같은 기록을 Supabase DB에도 함께 저장하도록 연결해 두었습니다(12-17). Supabase에서 처음 한 번 할 일(`supabase/setup_once.sql` 실행, 익명 로그인 켜기)을 하기 전까지는 브라우저에만 남습니다. 자세한 내용은 [`docs/team-dev/Supabase_연결.md`](docs/team-dev/Supabase_연결.md)를 보세요.
- 예약 내역과 MY의 입장 QR은 입장 코드(예: `DEMO-B001`)를 담은 진짜 QR이고, 가운데에 나들목 심벌이 들어갑니다. 시연용이라 실제 입장에는 쓰지 않습니다.
- 회차 상태가 골고루 보이도록 **시연 기준 시각을 2026-12-28 12:00으로 고정**했습니다. 바꾸려면 `assets/js/app.js` 위쪽의 `NOW` 값을 고치세요.

## 발표하는 방법

- **파일**: [`docs/presentation/nadeulmok_presentation_final.html`](docs/presentation/nadeulmok_presentation_final.html) 하나에 사진·글꼴·리모컨 스크립트가 다 들어 있습니다. 영상 3개는 옆 `video/` 폴더에서 불러오므로 `docs/presentation/` 폴더째 옮겨서 엽니다. 고칠 때는 `index.html`을 고치고 `docs/presentation`에서 `python3 tools/build_single.py`로 다시 만듭니다.
- **두 화면 연결**: 노트북을 프로젝터에 연결하고 Windows에서 `Win+P` → **확장**을 고릅니다. 크롬·엣지로 발표자료를 열어 프로젝터 화면으로 옮긴 뒤 `F`로 전체 화면을 켭니다.
- **발표자 창**: `S`를 누르면 노트북 화면에 둘 발표자 창이 따로 열립니다. 지금 장의 원고, 다음 장 미리 보기, 지난 시간과 20분 기준 남은 시간이 나옵니다. 팝업이 막히면 주소창 오른쪽 팝업 아이콘에서 허용하고 다시 `S`를 누릅니다.
- **휴대폰 리모컨**: 발표자료에서 `R`을 누르면 네 글자 방 코드와 QR이 뜹니다 (발표자 창이 열려 있으면 그 창에만 떠서 프로젝터에는 안 보입니다). 휴대폰 카메라로 QR을 찍으면 [`remote.html`](docs/presentation/remote.html)이 열려 지금 장의 원고, 다음 장 제목, 지난 시간과 남은 시간, 큰 **이전**·**다음** 버튼이 나옵니다. 노트북 키로 넘겨도 휴대폰이 따라옵니다. 코드는 노트북에 기억돼서 새로고침해도 다시 붙고, `R` 창의 **새 코드**로 바꾸거나 **리모컨 끄기**로 끕니다. 노트북과 휴대폰 둘 다 인터넷이 필요합니다 (Supabase Realtime의 공개 broadcast 채널만 쓰고 표나 로그인은 쓰지 않습니다). 인터넷이 끊겨도 노트북 키로는 그대로 넘어가고, 다시 연결되면 저절로 붙습니다. 덱을 파일로 열어도 QR은 사이트의 `remote.html`로 연결됩니다.
- **키**: `→`·스페이스·`Enter`·`PageDown` 다음 장, `←`·`PageUp` 이전 장, `Home`·`End` 처음·끝, `N` 메모 창, `S` 발표자 창, `R` 휴대폰 리모컨, `P` 영상 재생, `F` 전체 화면, `L` 32장 언어 토글.
- **원고**: 발표자 메모가 20분 발표 원고입니다 (약 19분). 같은 원고를 [`docs/presentation/발표_나레이션_원고.md`](docs/presentation/발표_나레이션_원고.md)에 장별 예상 시간과 함께 두었습니다.

## 폴더 구조

```
nadeulmok/
├─ index.html              시작 화면 (화면·폴더 바로가기)
├─ README.md               이 문서
├─ CLAUDE.md               모든 팀원의 Claude가 따르는 규칙
├─ .claude/agents/         사이트에 붙인 에이전트 5개의 작업 지침 (첫 방문 대시보드, 자동완성 글쓰기, 승인·게시, 댓글 검사, 취향 추천)
├─ site/                   바로 열리는 HTML 화면 (PC웹·모바일웹 한 코드)
│  ├─ index.html           홈·탐색            (M-01 / W-01)
│  ├─ search.html          검색
│  ├─ about.html           서비스 소개
│  ├─ room.html            공간 상세·피드       (M-02 / W-02)   ?id=a01
│  ├─ room-experiences.html 작업실 방문 회차                   ?id=a01
│  ├─ room-store.html      한정 판매 (2단계 미리보기)          ?id=a01
│  ├─ post.html            게시물 상세·댓글                    ?id=p001
│  ├─ subscribe.html       콜렉터 구독·결제   (M-03 / W-03)   ?id=a01
│  ├─ book.html            방문 예약          (M-04 / W-04)   ?slot=s001
│  ├─ my.html              MY                 (M-05)
│  ├─ my-rooms.html        내 공간(팔로우)
│  ├─ my-bookings.html     예약 내역·QR
│  ├─ my-subscriptions.html 구독 관리·해지
│  ├─ login.html           로그인 안내        (M-06)
│  ├─ studio.html          운영자 스튜디오    (W-05)          ?id=a04
│  ├─ admin.html           관리자
│  ├─ video.html           나들목 영상 (홍보 영상·인스타풍 영상)
│  ├─ terms.html           이용약관
│  └─ privacy.html         개인정보처리방침
├─ assets/
│  ├─ css/tokens.css       색·글꼴 토큰 (BI 확정색)
│  ├─ css/base.css         공통 스타일, 860px 기준 PC/모바일 배치 전환
│  ├─ js/app.js            공통 기능과 화면별 그리기 (PAGES.홈 … PAGES.admin)
│  ├─ js/data.js           data/db_seed.json 을 브라우저용으로 감싼 파일 (자동 생성)
│  ├─ js/supabase-sync.js  내 활동(팔로우·구독·예약 등)을 Supabase DB에도 저장 (app.js가 불러옴)
│  ├─ js/first-visit-dashboard.js, auto-complete-post.js, comment-moderation.js, taste-recommender.js  에이전트 화면 기능
│  ├─ js/chip-scroll.js    화풍 칩 줄 가로 넘기기 (모바일)
│  ├─ js/qr-symbol.js      입장 QR을 가운데 나들목 심벌을 넣어 그림 (사이트 MY·예약 내역, 데모 예약 완료)
│  ├─ js/vendor/supabase.js  Supabase 브라우저 라이브러리 (supabase-js 2.120.1, MIT)
│  ├─ js/vendor/qrcode.js  QR 만드는 라이브러리 (qrcode-generator 2.0.4, MIT)
│  ├─ fonts/               나들목체 woff2·ttf, nadeulmok-sans.css, OFL.txt(라이선스)
│  ├─ images/              logo-mark.svg(BI 기본 심볼, 탭 아이콘), hobby-symbol-on-navy.svg, qr_nadeulmok-art.svg(배포 사이트 QR), art/(시연용 그림, tools/make_art.py로 만듦), bi-reference.png(BI 참고안)
│  └─ videos/              홍보 영상 2개(hyper·lemoopuscar)와 인스타풍 영상. site/video.html은 lemoopuscar 영상과 인스타풍 영상을 씀
├─ data/
│  ├─ db_schema.json       DB 구조 16개 테이블 (Supabase 기준)
│  ├─ db_seed.json         시연 데이터 (공간 27, 회차 75, 글 50 …)
│  └─ artists_data.json    가상 서울 화가 25명 원본
├─ demo/                  나들목 데모 (최종 시연용 페이지 원본, 팀 작업)
├─ supabase/
│  ├─ migrations/0001_init.sql          DB 표 16개
│  ├─ migrations/0002_connect_site.sql  좋아요 표, 접근 규칙(RLS), 예약 함수
│  ├─ seed.sql                          시연 데이터 (자동 생성)
│  └─ setup_once.sql                    빈 프로젝트에 한 번 붙여 넣는 파일 (0001+0002+seed, 자동 생성)
├─ docs/
│  ├─ 00_기획요약.md        기획서 핵심과 링크
│  ├─ 서비스_컨셉.md       서비스 컨셉 파일 (출발점)
│  ├─ 취향커뮤니티_프로젝트_인수인계.md   첫 인수인계 (업무 분장, 일정, DB, 확인 사항)
│  ├─ 작업기록.md          지금까지 합친 PR을 날짜별로 정리
│  ├─ team-dev/            팀원 시작 안내, 역할 분담, 저장소·배포 설정, Supabase 연결, 에이전트 적용 학습서
│  ├─ design-guide/        디자인 가이드 v1.0 (md 글 + index.html 보기)
│  ├─ tutorial/            나들목 제작 과정 자습서 (index.html)
│  ├─ guide/               나들목 서비스 제작 가이드 (역할별 장, html)
│  ├─ presentation/        발표자료 (index.html 원본, nadeulmok_presentation_final.html 단일 파일 최종본, 발표_나레이션_원고.md 20분 원고, remote.html 휴대폰 리모컨, vendor/ 리모컨용 라이브러리, tools/ 다시 만드는 스크립트)
│  ├─ team-guide/          팀 인수인계·스타일·작업 가이드, Claude 시작 프롬프트
│  └─ fan-subscription-handoff/  팬 구독 방향 자료 (트렌드, 화면 기획, 기사 정리)
└─ tools/
   ├─ build_data.py        data/db_seed.json → assets/js/data.js
   ├─ make_art.py          시연용 그림 assets/images/art/*.svg
   ├─ schema_to_sql.py     data/db_schema.json → supabase/migrations/0001_init.sql
   └─ seed_to_sql.py       data/db_seed.json → supabase/seed.sql, supabase/setup_once.sql
```

## 데이터를 고칠 때

1. `data/db_seed.json` 을 고칩니다. (예: 작가 소개, 회차 날짜, 가격)
2. 이 폴더에서 명령 창을 열고 `python tools/build_data.py` 를 실행합니다.
3. 브라우저를 새로고침하면 바뀐 내용이 보입니다.

브라우저는 더블클릭으로 연 파일에서 JSON을 직접 읽지 못해서, 같은 내용을 `assets/js/data.js` 로 한 번 감싸 둡니다. 파이썬이 없으면 Claude에게 "data.js 다시 만들어 줘"라고 부탁하세요.

## 디자인 기준

| 항목 | 값 |
|---|---|
| Coral (주 버튼·강조) | `#FF5A36` |
| Green (예약 가능·콜렉터) | `#246B4B` |
| Amber (배지·오픈 예정) | `#FFB31A` |
| Navy (글자·진한 바탕) | `#1A283C` |
| Ivory (바탕) | `#F9F6F1` |
| 글꼴 | 나들목체 (Nadeulmok Sans, SIL OFL), 없으면 Pretendard → 맑은 고딕 |

- 색과 글꼴은 `assets/css/tokens.css` 한 곳에서 바꾸면 모든 화면에 반영됩니다.
- 나들목 사이트(`site/`), 시연 데모(`demo/`), 기획서, 페이지 시안 모두 BI 확정색과 나들목체로 통일했습니다 (12월 11일).

## 실제 개발로 넘어갈 때

기획서의 Next.js + Supabase + Vercel 구조로 옮길 때 이렇게 대응됩니다.

| 이 폴더 | Next.js (기획서) |
|---|---|
| site/index.html | app/(public)/page.tsx |
| site/room.html?id= | app/(public)/rooms/[slug]/page.tsx |
| site/room-experiences.html | app/(public)/rooms/[slug]/experiences/page.tsx |
| site/room-store.html | app/(public)/rooms/[slug]/store/page.tsx |
| site/post.html | app/(public)/rooms/[slug]/posts/[id]/page.tsx |
| site/subscribe.html | app/(member)/subscribe/[slug]/page.tsx |
| site/book.html | app/(member)/book/[slotId]/page.tsx |
| site/my*.html | app/(member)/my/… |
| site/studio.html | app/(host)/studio/ |
| site/admin.html | app/(admin)/admin/ |
| assets/css/tokens.css | styles/tokens.css |
| data/*.json | data/ (이후 lib/db/ 에서 Supabase로 교체) |
| supabase/migrations/ | supabase/migrations/ (그대로) |

## 참고 링크

- 기획서: https://claude.ai/artifact/3Xba5LBhXCiPu3usuKYpvu
- 페이지 시안 (PC웹·모바일웹): https://claude.ai/artifact/1BzDACuXGupQF9tvTghTsR
- 팀 가이드: https://claude.ai/artifact/CdFND6zY8KogvQ95TPNJR2
- BI 피그마: https://www.figma.com/design/ghJnecy08ei62TzEkzWRsr
