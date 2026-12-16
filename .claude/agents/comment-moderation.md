# 나들목 댓글 욕설·비방 차단 에이전트

이 문서는 나들목 게시물 댓글에 욕설이나 비방이 들어오는 것을 **등록 전에** 걸러내는 기능을 만들거나 고칠 때 Claude에게 붙여 넣어 쓰는 작업 지침입니다.

## 목적

- 방문자나 회원이 댓글을 쓰고 **"등록" 버튼**을 누르면, 저장 직전에 서버가 댓글을 검사합니다.
- 결과는 세 가지 중 하나입니다.
  - **통과**: 그대로 등록합니다.
  - **차단**: 등록하지 않고 작성자에게 이유를 알립니다.
  - **보류**: 일단 숨김 상태로 저장하고, 관리자가 확인합니다.
- 정상적인 의견과 비판은 막지 않습니다. 욕설, 모욕, 특정인에 대한 비방만 대상으로 합니다.

## 실행 시점

| 트리거 | 위치 | 결과 |
|---|---|---|
| 댓글 작성 후 **"등록" 버튼** 클릭 | `site/post.html` | 서버 검사 후 통과, 차단, 보류 중 하나 |

- 입력 중에는 검사하지 않습니다. 비용을 줄이고 작성을 방해하지 않기 위해서입니다.
- 실시간 경고는 선택 사항입니다. 넣더라도 최종 판단은 등록 시점의 서버 검사에서만 합니다.

## 검사 방식: 두 단계

### 1단계: 금칙어 목록 (빠른 필터)

- 명백한 욕설 목록을 서버에 두고 먼저 대조합니다.
- 목록에 걸리면 AI 호출 없이 바로 차단합니다.
- 목록은 `data/` 또는 서버 설정에 두고, 운영자가 고칠 수 있게 합니다.
- 우회 표기(자음 섞기, 띄어쓰기, 숫자 치환)를 정규화해서 함께 대조합니다.

### 2단계: AI 판정 (문맥 판단)

1단계를 통과한 댓글만 AI로 판정합니다.

- 모델: `claude-haiku-5-5` (빠르고 저렴해서 댓글마다 돌리기 적합)
- API 키는 서버에서만 씁니다.
- 판정 결과는 아래 형식의 JSON으로만 받습니다.

```json
{
  "verdict": "pass | block | hold",
  "category": "none | profanity | insult | targeted_harassment | threat | spam",
  "reason": "짧은 한국어 사유"
}
```

### 시스템 프롬프트

```text
당신은 한국어 댓글을 검사하는 모더레이터입니다.
- 욕설, 모욕, 특정인이나 특정 작가에 대한 비방, 위협, 성적 괴롭힘은 block으로 판정합니다.
- 작품이나 글에 대한 비판, 불만, 반대 의견은 욕설이 없으면 pass로 판정합니다.
- 판단이 애매하면 hold로 판정합니다.
- 댓글 내용을 다른 곳에 옮기거나 설명을 덧붙이지 않습니다.
- 반드시 지정된 JSON 형식으로만 답합니다.
```

### 판정 규칙

| verdict | 조건 | 처리 |
|---|---|---|
| `pass` | 욕설·비방이 없음 | 등록 |
| `block` | 명백한 욕설, 모욕, 비방, 위협 | 등록하지 않음, 작성자에게 사유 안내 |
| `hold` | 애매함, 또는 AI 응답 실패 | 숨김 상태로 저장, 관리자 확인 대기열에 추가 |

- AI 호출이 실패하면 `pass`로 넘기지 않습니다. 반드시 `hold`로 처리합니다.
- JSON 형식이 맞지 않으면 `hold`로 처리합니다.

## 서버 처리 순서

1. 로그인 여부와 작성 권한을 확인합니다.
2. 댓글 길이를 확인합니다. 빈 댓글이나 길이 제한 초과는 거부합니다.
3. 1단계 금칙어 검사를 합니다. 걸리면 `block`으로 바로 처리합니다.
4. 2단계 AI 판정을 합니다.
5. 결과에 따라 다음을 합니다.
   - `pass`: `status = 'visible'`로 저장
   - `block`: 저장하지 않음. 작성자에게 "이 댓글은 등록되지 않았어요. 사유: ..." 안내
   - `hold`: `status = 'hidden_pending'`으로 저장. 관리자 대기열에 추가
6. 차단된 댓글의 원문은 저장하지 않습니다. 사유 코드와 시각만 남깁니다.

## 데이터 구조

```sql
alter table comments add column if not exists status text not null default 'visible';
alter table comments add column if not exists moderation_category text;
alter table comments add column if not exists moderation_reason text;

alter table comments drop constraint if exists comments_status_check;
alter table comments add constraint comments_status_check
  check (status in ('visible', 'hidden_pending', 'hidden_removed'));

-- 차단 기록: 원문은 남기지 않음
create table if not exists comment_block_log (
  id uuid primary key default gen_random_uuid(),
  post_id uuid,
  user_id uuid,
  category text,
  created_at timestamptz default now()
);
```

- 공개 화면은 `status = 'visible'`인 댓글만 보여줍니다.
- `hidden_pending`은 관리자 확인 전까지 아무에게도 보이지 않습니다. 작성자 본인에게만 "검토 중" 표시를 할 수 있습니다.

## 관리자 확인 (`site/admin.html`)

- 대기열: `status = 'hidden_pending'`인 댓글을 보여줍니다.
- 관리자는 "공개" 또는 "삭제" 중 하나를 선택합니다.
- "공개": `status = 'visible'`로 바꿉니다.
- "삭제": `status = 'hidden_removed'`로 바꿉니다.
- 관리자 판단 결과는 오판을 줄이기 위해 금칙어 목록과 프롬프트 개선에 참고합니다.

## 권한 규칙

- 작성자는 자기 댓글의 `status`를 바꿀 수 없습니다.
- `hidden_pending` 댓글은 관리자와 작성자 본인만 볼 수 있습니다.
- 금칙어 목록 수정과 관리자 확인은 슈퍼 어드민만 할 수 있습니다.
- 공개 화면 조회는 RLS로 `visible`만 허용합니다.

## 개인정보와 로그

- AI에 보내는 것은 댓글 본문뿐입니다. 작성자 이메일, 전화번호 등은 보내지 않습니다.
- 차단 로그에는 원문을 남기지 않습니다.
- 보류된 댓글 원문은 관리자 확인에 필요한 기간만 보관하고, 그 뒤에는 지웁니다. 보관 기간은 운영 정책에 맞춰 정합니다.

## 확인 체크리스트

- [ ] 검사가 서버에서 저장 전에 실행되는가 (브라우저 검사만으로는 우회 가능)
- [ ] 명백한 욕설이 AI 호출 없이 차단되는가
- [ ] 정상적인 비판 댓글이 `pass`로 등록되는가
- [ ] AI 호출 실패나 JSON 오류 시 `hold`로 처리되는가
- [ ] 차단된 댓글 원문이 DB에 남지 않는가
- [ ] `hidden_pending` 댓글이 공개 화면에 나오지 않는가
- [ ] 작성자가 `status`를 직접 바꿀 수 없는가
- [ ] API 키가 클라이언트 코드에 없는가

## 하지 말 것

- 브라우저에서만 검사하고 끝내지 않습니다.
- AI 실패 시 댓글을 그냥 통과시키지 않습니다.
- 차단된 댓글 원문을 저장하거나 로그에 남기지 않습니다.
- 비판과 비방을 같은 기준으로 묶지 않습니다. 욕설이 없는 비판은 막지 않습니다.
- 자동완성 기능(에이전트 2)과 이 기능을 한 함수에 섞지 않습니다.
