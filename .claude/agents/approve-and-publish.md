# 나들목 승인·게시 에이전트

이 문서는 슈퍼 어드민이 작가의 자동완성 글을 확인하고 **승인하거나 반려하는 기능**을 만들거나 고칠 때 Claude에게 붙여 넣어 쓰는 작업 지침입니다. 작가가 글을 요청하는 쪽은 `auto-complete-post.md`에서 다룹니다.

## 목적

- 작가가 요청한 완성본(`status = 'ai_pending'`)을 슈퍼 어드민이 검토합니다.
- **"승인"을 누르면 공개(`published`)**, **"반려"를 누르면 사유와 함께 되돌립니다.**
- 공개는 슈퍼 어드민의 클릭에서만 일어납니다. AI가 공개하지 않습니다.

## 실행 시점

| 트리거 | 화면 | 결과 |
|---|---|---|
| 슈퍼 어드민이 **"승인" 버튼** 클릭 | `site/admin.html` | `published`로 바뀌고 공개 |
| 슈퍼 어드민이 **"반려" 버튼** 클릭 | `site/admin.html` | `rejected`로 바뀌고 사유 저장 |
| 슈퍼 어드민이 **"수정 후 승인" 버튼** 클릭 | `site/admin.html` | 편집한 본문으로 공개 |

자동 실행은 없습니다. 목록을 여는 것만으로는 상태가 바뀌지 않습니다.

## 상태 전이

```text
draft ──(작가 자동완성 요청)──▶ ai_pending
ai_pending ──(승인)──▶ published
ai_pending ──(수정 후 승인)──▶ published
ai_pending ──(반려)──▶ rejected
rejected ──(작가 재요청)──▶ ai_pending
published ──▶ (이 기능에서는 되돌리지 않음)
```

- `ai_pending`이 아닌 글은 승인할 수 없습니다. 이미 처리된 글을 다시 승인하지 않도록 막습니다.
- `published`에서 `draft`로 되돌리는 기능은 이 에이전트에 넣지 않습니다.

## 서버 함수 (승인 처리)

승인과 반려는 **서버 함수에서만** 처리합니다. 브라우저에서 `status`를 직접 바꾸면 안 됩니다.

### 승인 처리 순서

1. 요청자가 로그인했는지 확인합니다.
2. 요청자가 슈퍼 어드민인지 확인합니다. 역할 정보는 서버에서 조회합니다. 요청 본문에 든 값은 믿지 않습니다.
3. 글이 `status = 'ai_pending'`인지 확인합니다. 아니면 "이미 처리된 글입니다."를 돌려줍니다.
4. 공개할 본문을 정합니다.
   - "승인": `ai_body`를 공개 본문으로 씁니다.
   - "수정 후 승인": 관리자가 보낸 `edited_body`를 씁니다. 길이와 금칙어를 한 번 더 검사합니다.
5. 공개 본문을 `published_body`에 저장하고 `status = 'published'`로 바꿉니다.
6. `reviewed_by`(관리자 ID)와 `reviewed_at`(현재 시각)을 기록합니다.
7. 작가에게 승인 알림을 보냅니다. 알림이 실패해도 승인은 유지합니다.

### 반려 처리 순서

1. 1~3번은 승인과 같습니다.
2. 반려 사유(`reject_reason`)가 비어 있으면 거부합니다. 사유는 필수입니다.
3. `status = 'rejected'`로 바꾸고 `reviewed_by`, `reviewed_at`, `reject_reason`을 기록합니다.
4. 작가에게 반려 사유와 함께 알림을 보냅니다.

## 데이터 구조

`auto-complete-post.md`에서 추가한 컬럼에 더해 아래가 필요합니다.

```sql
alter table posts add column if not exists published_body text;
alter table posts add column if not exists reviewed_at timestamptz;
```

- `published_body`: 공개 화면이 보여줄 최종 본문입니다. 공개 화면은 이 값만 읽습니다.
- `reviewed_by`, `reviewed_at`, `reject_reason`: 누가 언제 어떤 이유로 처리했는지 남기는 기록입니다.

## 관리자 화면 (`site/admin.html`)

- 대기 목록: `status = 'ai_pending'`인 글을 오래된 순서로 보여줍니다.
- 비교 보기: 작가 원문(`original_body`)과 완성본(`ai_body`)을 나란히 보여줍니다.
- 버튼 3개: "승인", "수정 후 승인", "반려". 반려는 사유 입력창을 먼저 띄웁니다.
- 처리 후 목록에서 바로 빠지도록 합니다.
- 관리자가 아닌 사용자에게는 이 화면을 보여주지 않습니다.

## 권한 규칙

- 슈퍼 어드민만 승인과 반려를 호출할 수 있습니다.
- 작가는 `status`, `published_body`, `reviewed_by`를 직접 바꿀 수 없습니다.
- 공개 화면은 `status = 'published'`인 글의 `published_body`만 읽습니다.
- Supabase RLS 정책으로 위 제한을 강제합니다. 화면에서만 막는 것은 충분하지 않습니다.

## 확인 체크리스트

- [ ] 승인 전에는 글이 공개 화면에 나오지 않는가
- [ ] 관리자 권한을 서버에서 확인하는가
- [ ] `ai_pending`이 아닌 글을 승인하면 거부되는가
- [ ] 반려 사유가 없으면 반려가 거부되는가
- [ ] 승인 시 `reviewed_by`, `reviewed_at`이 기록되는가
- [ ] "수정 후 승인"에서 편집한 본문에 금칙어 검사를 하는가
- [ ] 작가가 `published`를 직접 만들 수 없는가
- [ ] 알림이 실패해도 승인 결과가 유지되는가

## 하지 말 것

- 자동으로 공개하지 않습니다. 반드시 관리자의 클릭이 필요합니다.
- 브라우저에서 `status`를 직접 바꾸지 않습니다.
- `original_body`를 승인 과정에서 덮어쓰지 않습니다.
- 반려 사유 없이 반려하지 않습니다.
- 댓글 차단(에이전트 3)과 이 기능을 한 함수에 섞지 않습니다.
