-- 나들목 0002: 사이트 연결용 보완 (0001_init.sql 다음에 실행)
-- 하는 일
--  1) 로그인(Supabase Auth)한 사람을 users 표에 자동으로 넣기
--  2) 시드에만 있던 칸(rooms.genre_group·area·mood), 좋아요 표(likes) 더하기
--  3) 접근 규칙(RLS 정책)과 권한: 공개 정보는 누구나 읽고, 내 활동은 로그인한 본인만 쓰고 읽기
--  4) 예약·예약 취소·시연 계정 불러오기 함수(RPC): 정원 확인처럼 브라우저에 맡기면 안 되는 일
-- 시연용 정적 사이트(assets/js/supabase-sync.js)가 익명 로그인으로 이 표들에 씁니다.

-- ───────── 1) 구조 보완 ─────────
-- 준비 중인 공간은 아직 운영자가 없음 (시드 r-place-01, r-brand-01)
alter table rooms alter column host_user_id drop not null;
alter table rooms add column if not exists genre_group text;
alter table rooms add column if not exists area text;
alter table rooms add column if not exists mood text[];

-- 좋아요 (접근 규칙에 있으나 0001에 빠져 있던 표)
create table if not exists likes (
  user_id uuid not null references users(id) on delete cascade,
  post_id text not null references posts(id) on delete cascade,
  created_at timestamptz default now(),
  primary key (user_id, post_id)
);
alter table likes enable row level security;

-- 시연 주문은 결제 없이 '접수'만 함
alter table orders drop constraint if exists orders_status_check;
alter table orders add constraint orders_status_check check (status in ('requested', 'paid', 'shipped', 'delivered', 'refunded'));

-- 자주 찾는 칸 색인
create index if not exists follows_room_idx on follows(room_id);
create index if not exists likes_post_idx on likes(post_id);
create index if not exists comments_post_idx on comments(post_id);
create index if not exists bookings_user_idx on bookings(user_id);
create index if not exists bookings_slot_idx on bookings(slot_id);
create index if not exists subscriptions_user_idx on subscriptions(user_id);
create index if not exists visit_passes_user_idx on visit_passes(user_id);
create index if not exists orders_user_idx on orders(user_id);

-- ───────── 2) 로그인한 사람을 users 표에 넣기 ─────────
-- 익명 로그인도 회원 한 명으로 들어옵니다. 닉네임은 로그인할 때 보낸 값(없으면 '메이트').
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (id, nickname, email, role, adult_verified, identity_verified, interests, created_at)
  values (new.id, coalesce(nullif(new.raw_user_meta_data ->> 'nickname', ''), '메이트'), new.email, 'member', false, false, '{}', now())
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ───────── 3) 권한과 접근 규칙(RLS) ─────────
-- 표 권한을 한 번 비우고 필요한 것만 다시 줍니다 (프로젝트의 '새 표 자동 권한' 설정과 상관없이 같은 결과).
revoke all on all tables in schema public from anon, authenticated;
grant usage on schema public to anon, authenticated;

-- 누구나 읽는 공개 정보 (비로그인도 메이트와 같은 보기 범위)
grant select on rooms, tiers, posts, comments, experience_slots, products to anon, authenticated;
-- 회원: 이메일은 빼고 닉네임까지만 공개
grant select (id, nickname, role, created_at) on users to anon, authenticated;
grant update (nickname, interests) on users to authenticated;
-- 체험: 작업실 주소(address_private)는 공개 목록에서 뺌 (예약 확정 뒤 서버에서 따로 안내)
grant select (id, room_id, kind, title, area, duration_min, min_tier_level, description, cancel_policy) on experiences to anon, authenticated;

-- 내 활동 (로그인 필요)
grant select, insert, delete on follows, likes to authenticated;
grant insert, delete on comments to authenticated;
grant select, insert, update on subscriptions to authenticated;
grant select, insert on visit_passes to authenticated;
grant select on bookings to authenticated;          -- 예약 만들기·취소는 아래 함수로만
grant select, insert on orders to authenticated;
grant select on payments to authenticated;          -- 결제 기록은 서버(결제 연동)만 씀
grant select, update on notifications to authenticated;
grant select, insert on reports to authenticated;
grant insert on posts to authenticated;             -- 공간 운영자만 (정책에서 확인)

-- 공개 읽기 정책
create policy "누구나 읽기" on rooms for select to anon, authenticated using (true);
create policy "누구나 읽기" on tiers for select to anon, authenticated using (true);
create policy "누구나 읽기" on posts for select to anon, authenticated using (true);
create policy "누구나 읽기" on comments for select to anon, authenticated using (true);
create policy "누구나 읽기" on experiences for select to anon, authenticated using (true);
create policy "누구나 읽기" on experience_slots for select to anon, authenticated using (true);
create policy "누구나 읽기" on products for select to anon, authenticated using (true);
create policy "누구나 읽기" on users for select to anon, authenticated using (true);
create policy "내 정보 고치기" on users for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- 팔로우·좋아요: 본인 것만 보고, 더하고, 지움
create policy "내 팔로우 보기" on follows for select to authenticated using (user_id = (select auth.uid()));
create policy "내 팔로우 더하기" on follows for insert to authenticated with check (user_id = (select auth.uid()));
create policy "내 팔로우 지우기" on follows for delete to authenticated using (user_id = (select auth.uid()));
create policy "내 좋아요 보기" on likes for select to authenticated using (user_id = (select auth.uid()));
create policy "내 좋아요 더하기" on likes for insert to authenticated with check (user_id = (select auth.uid()));
create policy "내 좋아요 지우기" on likes for delete to authenticated using (user_id = (select auth.uid()));

-- 댓글: 누구나 읽고, 본인 이름으로만 쓰고 지움. 운영자 답글 표시는 일반 회원이 못 붙임
create policy "내 댓글 쓰기" on comments for insert to authenticated
  with check (user_id = (select auth.uid()) and coalesce(is_host_reply, false) = false);
create policy "내 댓글 지우기" on comments for delete to authenticated using (user_id = (select auth.uid()));

-- 글: 그 공간 운영자만 씀
create policy "운영자 글쓰기" on posts for insert to authenticated
  with check (exists (select 1 from rooms r where r.id = room_id and r.host_user_id = (select auth.uid())));

-- 콜렉터 구독: 본인 것만 (시연이라 결제 없이 저장. 실서비스는 결제 확인 뒤 서버가 만듦)
create policy "내 구독 보기" on subscriptions for select to authenticated using (user_id = (select auth.uid()));
create policy "내 구독 만들기" on subscriptions for insert to authenticated with check (user_id = (select auth.uid()));
create policy "내 구독 바꾸기" on subscriptions for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- 무료 방문권: 내 구독에 딸린 것만 만들 수 있고, 사용 표시는 예약 함수가 함
create policy "내 방문권 보기" on visit_passes for select to authenticated using (user_id = (select auth.uid()));
create policy "내 방문권 만들기" on visit_passes for insert to authenticated
  with check (user_id = (select auth.uid()) and used_booking_id is null
    and exists (select 1 from subscriptions s where s.id = subscription_id and s.user_id = (select auth.uid()) and s.room_id = visit_passes.room_id));

-- 예약: 본인, 그리고 그 공간 운영자만 봄 (연락처 포함)
create policy "내 예약과 내 공간 예약 보기" on bookings for select to authenticated using (
  user_id = (select auth.uid())
  or exists (select 1 from experience_slots s join experiences e on e.id = s.experience_id join rooms r on r.id = e.room_id
             where s.id = bookings.slot_id and r.host_user_id = (select auth.uid())));

-- 주문: 본인 것만, 결제 없는 '접수' 상태로만 만듦
create policy "내 주문 보기" on orders for select to authenticated using (user_id = (select auth.uid()));
create policy "내 주문 접수" on orders for insert to authenticated
  with check (user_id = (select auth.uid()) and status = 'requested');

create policy "내 결제 기록 보기" on payments for select to authenticated using (user_id = (select auth.uid()));
create policy "내 알림 보기" on notifications for select to authenticated using (user_id = (select auth.uid()));
create policy "내 알림 읽음 표시" on notifications for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "내 신고 보기" on reports for select to authenticated using (user_id = (select auth.uid()));
create policy "신고하기" on reports for insert to authenticated with check (user_id = (select auth.uid()));

-- ───────── 4) 함수(RPC) ─────────
-- 예약 번호 등 내 활동의 id는 "로그인 id:브라우저 id" 꼴입니다 (여러 사람이 같은 번호를 쓰지 않게).

-- 예약 확정: 회차가 열려 있고 자리가 남을 때만, 한 번에(잠금) 처리
-- 콜렉터 먼저 예약 기간은 사이트의 시연 시각(2026-12-28)으로 화면에서 판단하므로 여기서는 보지 않습니다.
create or replace function public.book_slot(
  p_id text, p_slot_id text, p_headcount integer, p_amount integer,
  p_phone text default null, p_qr_code text default null, p_visit_pass_id text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  s public.experience_slots%rowtype;
  slot_room text;
begin
  if uid is null then raise exception '로그인이 필요해요'; end if;
  if p_id is null or left(p_id, 37) <> uid::text || ':' then raise exception '예약 번호 형식이 맞지 않아요'; end if;
  if exists (select 1 from public.bookings where id = p_id) then return 'exists'; end if;
  if p_headcount is null or p_headcount < 1 or p_headcount > 2 then raise exception '인원은 1~2명이에요'; end if;

  select * into s from public.experience_slots where id = p_slot_id for update;
  if not found then raise exception '회차를 찾을 수 없어요'; end if;
  if s.status is distinct from 'open' then raise exception '예약할 수 없는 회차예요'; end if;
  if coalesce(s.booked, 0) + p_headcount > s.capacity then raise exception '남은 자리가 부족해요'; end if;
  if exists (select 1 from public.bookings where user_id = uid and slot_id = p_slot_id and status <> 'canceled') then
    raise exception '이미 예약한 회차예요';
  end if;

  if p_visit_pass_id is not null then
    select e.room_id into slot_room from public.experiences e where e.id = s.experience_id;
    if not exists (select 1 from public.visit_passes vp join public.subscriptions sb on sb.id = vp.subscription_id
                   where vp.id = p_visit_pass_id and vp.user_id = uid and vp.used_booking_id is null
                     and vp.room_id = slot_room and sb.status = 'active') then
      raise exception '쓸 수 있는 방문권이 아니에요';
    end if;
  end if;

  insert into public.bookings (id, slot_id, user_id, headcount, amount, phone, status, qr_code, created_at, visit_pass_id)
  values (p_id, p_slot_id, uid, p_headcount, greatest(coalesce(p_amount, 0), 0), p_phone, 'confirmed', p_qr_code, now(), p_visit_pass_id);
  update public.experience_slots
     set booked = coalesce(booked, 0) + p_headcount,
         status = case when coalesce(booked, 0) + p_headcount >= capacity then 'full' else status end
   where id = p_slot_id;
  if p_visit_pass_id is not null then
    update public.visit_passes set used_booking_id = p_id where id = p_visit_pass_id;
  end if;
  return 'ok';
end;
$$;

-- 예약 취소: 자리와 방문권을 돌려놓음
create or replace function public.cancel_booking(p_id text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  b public.bookings%rowtype;
begin
  if uid is null then raise exception '로그인이 필요해요'; end if;
  select * into b from public.bookings where id = p_id and user_id = uid for update;
  if not found then raise exception '예약을 찾을 수 없어요'; end if;
  if b.status = 'canceled' then return 'already'; end if;
  update public.bookings set status = 'canceled' where id = p_id;
  -- 시연 계정에서 복사해 온 예약(claim_demo_starter)은 자리 수를 늘리지 않았으므로 줄이지도 않음
  if not exists (select 1 from public.bookings sb where sb.user_id = md5('nadeulmok-seed:u1')::uuid
                 and uid::text || ':' || sb.id = p_id) then
    update public.experience_slots
       set booked = greatest(coalesce(booked, 0) - b.headcount, 0),
           status = case when status = 'full' then 'open' else status end
     where id = b.slot_id;
  end if;
  update public.visit_passes set used_booking_id = null where used_booking_id = p_id;
  return 'ok';
end;
$$;

-- 시연 계정 불러오기: 사이트의 데모 로그인은 시드 회원 '그림산책'(u1)으로 들어갑니다.
-- 새로 로그인한 회원에게 u1의 팔로우·구독·방문권·예약을 복사합니다 (회차 예약 수는 늘리지 않음). 여러 번 불러도 같음.
create or replace function public.claim_demo_starter()
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  seed uuid := md5('nadeulmok-seed:u1')::uuid;
  pre text;
begin
  if uid is null then raise exception '로그인이 필요해요'; end if;
  pre := uid::text || ':';
  insert into public.follows (user_id, room_id, created_at)
    select uid, room_id, created_at from public.follows where user_id = seed
    on conflict do nothing;
  insert into public.subscriptions (id, user_id, room_id, tier_id, billing_cycle, status, started_at, next_billing_at, billing_key_ref)
    select pre || id, uid, room_id, tier_id, billing_cycle, status, started_at, next_billing_at, 'demo'
    from public.subscriptions where user_id = seed
    on conflict (id) do nothing;
  insert into public.visit_passes (id, subscription_id, user_id, room_id, quarter, used_booking_id, expires_at)
    select pre || id, pre || subscription_id, uid, room_id, quarter, null, expires_at
    from public.visit_passes where user_id = seed
    on conflict (id) do nothing;
  insert into public.bookings (id, slot_id, user_id, headcount, amount, phone, status, qr_code, created_at, visit_pass_id)
    select pre || id, slot_id, uid, headcount, amount, phone, status, qr_code, created_at,
           case when visit_pass_id is null then null else pre || visit_pass_id end
    from public.bookings where user_id = seed
    on conflict (id) do nothing;
  update public.visit_passes vp set used_booking_id = pre || sp.used_booking_id
    from public.visit_passes sp
   where sp.user_id = seed and sp.used_booking_id is not null and vp.id = pre || sp.id and vp.used_booking_id is null;
  return 'ok';
end;
$$;

revoke execute on function public.book_slot(text, text, integer, integer, text, text, text) from public, anon;
revoke execute on function public.cancel_booking(text) from public, anon;
revoke execute on function public.claim_demo_starter() from public, anon;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
grant execute on function public.book_slot(text, text, integer, integer, text, text, text) to authenticated;
grant execute on function public.cancel_booking(text) to authenticated;
grant execute on function public.claim_demo_starter() to authenticated;
