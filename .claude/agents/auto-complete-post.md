# 나들목 글 자동완성 + 관리자 승인

이 문서는 나들목 작가가 짧게 쓴 글을 AI가 완성하고, 슈퍼 어드민이 확인한 뒤에만 공개되도록 만들거나 고칠 때 Claude에게 붙여 넣어 쓰는 작업 지침입니다.

## 목적

작가가 초안을 짧게 적고 **"자동완성" 버튼**을 누르면 AI가 글을 완성해 임시 저장합니다. 슈퍼 어드민이 `admin.html`에서 **"승인" 버튼**을 눌러야만 공개됩니다.

- AI가 글을 직접 공개하지 않습니다.
- 작가 원문은 항상 보존합니다.
- API 키는 브라우저에 두지 않고 서버 함수에서만 사용합니다.

## 흐름

| 단계 | 누가 | 화면 | 동작 |
|---|---|---|---|
| 1 | 작가 | `site/studio.html` | 짧은 초안 작성 |
| 2 | 작가 | `site/studio.html` | "자동완성" 클릭 → 서버 함수 호출 |
| 3 | 서버 | 서버 함수 | Claude API로 완성본 생성 → `ai_body` 저장, `status = ai_pending` |
| 4 | 작가 | `site/studio.html` | 완성본을 보고 "수정 요청" 또는 "승인 요청" 클릭 |
| 5 | 슈퍼 어드민 | `site/admin.html` | 대기 목록에서 원문과 완성본을 나란히 확인 |
| 6 | 슈퍼 어드민 | `site/admin.html` | "승인" 클릭 → `status = published`, 공개 |
| 6' | 슈퍼 어드민 | `site/admin.html` | "반려" 클릭 → `status = rejected`, 작가에게 사유 표시 |

## 데이터 구조

`posts` 테이블에 다음 컬럼이 있어야 합니다. 이미 있으면 맞춰서 쓰고, 없으면 추가합니다.

```sql
alter table posts add column if not exists original_body text;
alter table posts add column if not exists ai_body text;
alter table posts add column if not exists status text not null default 'draft';
alter table posts add column if not exists reviewed_by uuid;
alter table posts add column if not exists reject_reason text;

-- status 허용 값: draft | ai_pending | published | rejected
alter table posts drop constraint if exists posts_status_check;
alter table posts add constraint posts_status_check
  check (status in ('draft', 'ai_pending', 'published', 'rejected'));
```

- `original_body`: 작가가 쓴 원문. 자동완성으로 덮어쓰지 않습니다.
- `ai_body`: AI가 완성한 본문.
- `status`: 공개 여부를 정하는 값. 공개 화면은 `published`만 보여줍니다.

## 서버 함수 (작가 요청 처리)

서버 함수 하나가 아래 순서로 동작합니다. 브라우저에서 Claude API를 직접 호출하면 안 됩니다.

1. 요청한 사용자가 로그인했고, 해당 글의 작가 본인인지 확인합니다.
2. `original_body`가 비어 있으면 거부합니다.
3. 너무 짧은 초안(예: 20자 미만)은 완성을 거부하고 "조금 더 적어 주세요."를 돌려줍니다.
4. 아래 시스템 프롬프트와 원문으로 Claude API를 호출합니다.
5. 결과를 `ai_body`에 저장하고 `status = 'ai_pending'`으로 바꿉니다. `original_body`는 건드리지 않습니다.
6. 실패하면 상태를 바꾸지 않고 "잠시 후 다시 시도해 주세요."를 돌려줍니다.

### 모델

- 모델: `claude-sonnet-5-5`
- 최대 출력 길이: 글 길이에 맞춰 제한 (예: 2,000 토큰)

### 시스템 프롬프트

```text
당신은 나들목 작가의 글쓰기를 돕는 보조 작가입니다.
- 작가가 쓴 원문의 말투, 문장 길이, 주제를 그대로 유지합니다.
- 원문에 없는 사실(날짜, 가격, 수상 경력, 인물 경력)을 만들지 않습니다. 확인되지 않은 정보는 넣지 않습니다.
- 원문에 있는 내용을 빼지 않습니다. 부족한 부분만 자연스럽게 보충합니다.
- 한국어로 씁니다.
- 욕설, 비방, 특정인에 대한 공격적 표현을 넣지 않습니다.
- 결과는 본문만 출력합니다. 설명, 머리말, 인사말을 붙이지 않습니다.
```

### 사용자 메시지 형식

```text
[작가 원문]
{original_body}

위 원문을 바탕으로 글을 완성해 주세요.
```

## 관리자 화면 (`site/admin.html`)

- 대기 목록: `status = 'ai_pending'`인 글만 보여줍니다.
- 비교 화면: 원문과 완성본을 좌우로 나란히 보여줍니다.
- "승인": `status = 'published'`, `reviewed_by`에 관리자 ID 기록.
- "반려": `status = 'rejected'`, 사유를 `reject_reason`에 저장.
- 슈퍼 어드민이 아니면 이 화면과 승인 동작에 접근할 수 없어야 합니다.

## 권한 규칙

- 작가는 자기 글의 `original_body`, `ai_body`를 읽고 쓸 수 있습니다.
- 작가는 `status`를 `published`로 바꿀 수 없습니다. 이 값은 슈퍼 어드민 승인 함수에서만 바꿉니다.
- 공개 화면은 `status = 'published'`인 글의 `ai_body` 또는 `original_body` 중 승인된 본문만 보여줍니다. 승인 시 본문을 확정 저장하는 방식을 권장합니다.
- Supabase RLS로 위 규칙을 강제합니다. 화면에서만 막는 것은 충분하지 않습니다.

## 확인 체크리스트

- [ ] 작가가 "자동완성"을 누르기 전에는 AI가 호출되지 않는가
- [ ] 완성본이 `status = 'published'`로 바로 저장되지 않는가
- [ ] 원문(`original_body`)이 자동완성으로 바뀌지 않는가
- [ ] API 키가 브라우저 코드나 저장소에 없는가
- [ ] 작가가 상태를 직접 `published`로 바꿀 수 없는가
- [ ] 슈퍼 어드민이 아닌 사용자가 `admin.html` 승인 동작을 호출할 수 없는가
- [ ] 반려 시 사유가 저장되고 작가에게 보이는가
- [ ] AI가 원문에 없는 사실을 만들지 않도록 프롬프트에 명시되어 있는가

## 하지 말 것

- 자동완성 결과를 확인 없이 공개하지 않습니다.
- API 키를 클라이언트 코드에 넣지 않습니다.
- 작가 원문을 덮어쓰지 않습니다.
- 욕설이나 비방 표현이 포함된 글을 완성하지 않습니다.
- 댓글 차단 기능(에이전트 3)과 이 기능을 한 함수에 섞지 않습니다.
