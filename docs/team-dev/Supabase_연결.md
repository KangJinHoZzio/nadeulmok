# Supabase 연결 (2026-12-17)

나들목 사이트가 내 활동을 Supabase DB에도 저장하도록 연결했습니다. 화면은 지금처럼 브라우저 저장(localStorage)으로 그리고, 같은 내용을 DB에 한 번 더 저장합니다. 그래서 DB가 비었거나 닿지 않아도 사이트는 예전처럼 동작합니다.

- 프로젝트: `tzupulkphrbptsuyoqpj` (프랑크푸르트)
- 사이트에 넣은 키: 공개 키(publishable) 하나. 비밀 키(secret, service_role)와 DB 비밀번호는 저장소·채팅 어디에도 올리지 않습니다.

## 1. 처음 한 번 할 일 (Zio)

1. Supabase 대시보드 > **SQL Editor** > New query 에 `supabase/setup_once.sql` 전체를 붙여 넣고 **Run**.
   - 표 16개 + 좋아요 표, 접근 규칙(RLS), 예약 함수, 시연 데이터(공간 27, 회차 75, 글 50 …)가 들어갑니다.
   - 한 묶음으로 실행돼서 오류가 나면 아무것도 바뀌지 않습니다. 두 번 돌리면 '이미 있음' 오류가 납니다.
2. **Authentication > Sign In / Providers** 에서 **Allow anonymous sign-ins** 켜기.
   - 진짜 로그인이 생기기 전까지, 데모 로그인 버튼을 누르면 브라우저마다 익명 회원 한 명을 만듭니다.
   - 꺼 두면 DB에는 저장하지 않고 예전처럼 브라우저에만 저장합니다.
3. PR을 합치면 GitHub Pages가 몇 분 안에 갱신됩니다.

확인: 사이트에서 로그인 → 팔로우·좋아요·구독·예약을 한 뒤, 대시보드 **Table Editor** 의 `follows`, `likes`, `subscriptions`, `bookings` 에 줄이 생기면 됩니다. 브라우저 F12 Console에 `[나들목 DB]`로 시작하는 안내가 보이면 저장이 멈춘 이유입니다.

## 2. 무엇을 저장하나

| 화면 행동 | DB 표 | 방법 |
|---|---|---|
| 데모 로그인 | `users` (자동) | 익명 로그인 → 트리거가 회원 줄을 만듦. 시연 계정 '그림산책'의 팔로우·구독·방문권·예약을 복사 (`claim_demo_starter`) |
| 팔로우 / 좋아요 | `follows` / `likes` | 본인 줄만 넣고 지움 |
| 댓글 | `comments` | 본인 이름으로만 (시드 글에 단 댓글) |
| 콜렉터 구독·해지 | `subscriptions`, `visit_passes` | 결제 없이 저장 (시연) |
| 방문 예약·취소 | `bookings` | DB 함수 `book_slot`·`cancel_booking`이 정원·방문권을 확인하고 자리 수를 한 번에 바꿈 |
| 한정 판매 주문 | `orders` | 결제 없는 `requested`(접수) 상태 |

아직 브라우저에만 남는 것: 운영자 스튜디오 글쓰기, 자동완성 승인 대기, 관리자 화면. 글쓰기는 공간 운영자 권한이 있어야 해서 진짜 로그인 뒤에 옮깁니다.

화면에 보이는 숫자(팔로워 수, 남은 자리)는 아직 `data.js` 기준입니다. 여러 사람의 예약이 화면에 반영되게 하려면 다음 단계에서 DB를 읽어 오게 바꿉니다.

## 3. 접근 규칙 요약 (0002_connect_site.sql)

- 누구나 읽기: 공간, 등급, 글, 댓글, 체험, 회차, 상품, 회원 닉네임
- 숨김: 회원 이메일, 작업실 주소(`experiences.address_private`)
- 본인만: 팔로우·좋아요·구독·방문권·예약·주문·결제 기록·알림·신고
- 예약은 본인과 그 공간 운영자만 봄 (연락처 포함)
- 글쓰기는 그 공간 운영자만, 결제 기록은 서버만 씀

## 4. 다음 단계 계획 (아직 만들지 않음)

### 진짜 로그인 (Supabase Auth)
1. 카카오·Apple은 Supabase에 기본 제공 로그인이 있어 대시보드에서 앱 키를 넣으면 됩니다. 각 개발자 사이트에 앱 등록이 필요합니다. 네이버는 기본 목록에 없어 별도 연결이 필요합니다(확인 필요).
2. 로그인 시트의 버튼을 `supabase.auth.signInWithOAuth({ provider: "kakao" })`로 바꾸고, 돌아온 뒤 세션으로 `S.user`를 채웁니다.
3. 로그인하면 DB에서 내 팔로우·구독·예약을 읽어 와 화면을 그립니다 (지금은 쓰기만 함). 익명으로 쌓은 활동은 `linkIdentity`로 같은 회원에 이어 붙일 수 있습니다.
4. 공간 운영자는 `users.role = 'host'`와 `rooms.host_user_id`로 정하고, 스튜디오 글쓰기를 DB로 옮깁니다. 관리자 화면의 데모 아이디·비밀번호는 지우고 `role = 'admin'` 확인으로 바꿉니다.

### AI 호출을 서버 함수(Edge Functions)로
지금 자동완성(`auto-complete-post.js`)과 댓글 검사(`comment-moderation.js`)는 브라우저 안의 흉내(규칙)라 API 키가 없습니다. 실제 Claude API를 쓰려면 키를 브라우저에 두면 안 되므로:
1. Supabase CLI로 `supabase/functions/auto-complete/`, `moderate-comment/` 함수를 만들고 `supabase functions deploy`.
2. API 키는 `supabase secrets set ANTHROPIC_API_KEY=…`로 서버에만 넣습니다 (저장소·화면에 넣지 않음).
3. 함수는 로그인한 회원만 부르게(JWT 확인) 하고, 1인당 하루 호출 수를 제한합니다.
4. 브라우저는 `supabase.functions.invoke("auto-complete", { body: { text, type } })`로 부르고, 실패하면 지금의 흉내 결과로 돌아갑니다.
5. 자동완성 결과는 `post_drafts` 같은 표에 `ai_pending`으로 넣고, 관리자 승인 때 `posts`로 옮깁니다.

첫 방문 대시보드(`first-visit-dashboard.js`)는 `first_visit_summary` 함수를 부르도록 만들어져 있어, 그 함수를 DB에 추가하면 주소·키만 넣어 켤 수 있습니다.

## 5. 고칠 때
- 표를 바꾸면 `supabase/migrations/0003_…sql` 새 파일로 추가합니다 (이미 실행한 파일은 고치지 않음).
- 시연 데이터를 바꾸면 `python tools/seed_to_sql.py`로 `seed.sql`, `setup_once.sql`을 다시 만듭니다.
