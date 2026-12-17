-- 나들목 Supabase 한 번에 설정하기 (자동 생성: python tools/seed_to_sql.py)
-- 빈 Supabase 프로젝트의 SQL Editor에 이 파일 전체를 붙여 넣고 Run 을 한 번 누릅니다.
-- 표 16개 + 좋아요 표, 접근 규칙(RLS), 예약 함수, 시연 데이터가 들어갑니다.
-- 중간에 오류가 나면 아무것도 바뀌지 않습니다(한 묶음으로 실행). 이미 실행한 프로젝트에서 다시 돌리면 '이미 있음' 오류가 납니다.

begin;

-- ===== supabase/migrations/0001_init.sql =====
-- 나들목 DB 초안 (data/db_schema.json 에서 자동 생성). Supabase SQL Editor에 붙여 넣어 실행합니다.
-- 주의: 개발자가 검토한 뒤 쓰세요. RLS 정책은 아래 '접근 규칙'을 보고 직접 작성해야 합니다.

-- 회원. Supabase Auth와 1:1
create table users (
  id uuid primary key default gen_random_uuid(),
  nickname text,
  email text unique,
  role text check (role in ('member', 'host', 'admin')),
  adult_verified boolean,
  identity_verified boolean,
  interests text[],
  created_at timestamptz default now()
);

-- 공간. 작가·장소·브랜드 하나가 공간 하나
create table rooms (
  id text primary key,
  type text check (type in ('artist', 'place', 'brand')),
  host_user_id uuid not null references users(id),
  slug text unique,
  name text,
  category text,
  region text,
  intro text,
  story text,
  tags text[],
  profile_image_url text,
  cover_image_url text,
  follower_count integer,
  subscriber_count integer,
  modules text[],
  status text check (status in ('open', 'coming_soon', 'paused')),
  is_example boolean
);

-- 공간별 유료 등급. 콜렉터 하나 (메이트는 무료 기본 등급이라 행 없음)
create table tiers (
  id text primary key,
  room_id text not null references rooms(id),
  level integer,
  name text,
  price_monthly integer,
  price_yearly integer,
  capacity integer,
  benefits text[],
  is_recommended boolean
);

-- 무료 팔로우
create table follows (
  user_id uuid not null references users(id),
  room_id text not null references rooms(id),
  created_at timestamptz default now(),
  primary key (user_id, room_id)
);

-- 콜렉터 구독 (유료)
create table subscriptions (
  id text primary key,
  user_id uuid not null references users(id),
  room_id text not null references rooms(id),
  tier_id text not null references tiers(id),
  billing_cycle text check (billing_cycle in ('monthly', 'yearly')),
  status text check (status in ('active', 'canceled', 'past_due')),
  started_at timestamptz,
  next_billing_at timestamptz,
  billing_key_ref text
);

-- 공간 피드 게시물
create table posts (
  id text primary key,
  room_id text not null references rooms(id),
  type text check (type in ('photo', 'schedule', 'video', 'note')),
  min_tier_level integer,
  title text,
  content text,
  media jsonb,
  like_count integer,
  comment_count integer,
  created_at timestamptz default now()
);

-- 댓글
create table comments (
  id text primary key,
  post_id text not null references posts(id),
  user_id uuid not null references users(id),
  content text,
  is_host_reply boolean,
  created_at timestamptz default now()
);

-- 체험 상품. 작업실 방문이 기본
create table experiences (
  id text primary key,
  room_id text not null references rooms(id),
  kind text check (kind in ('studio_visit', 'talk', 'tour', 'tasting')),
  title text,
  area text,
  address_private text,
  duration_min integer,
  min_tier_level integer,
  description text,
  cancel_policy text
);

-- 체험 회차
create table experience_slots (
  id text primary key,
  experience_id text not null references experiences(id),
  start_at timestamptz,
  capacity integer,
  booked integer,
  price integer,
  member_price integer,
  early_open_at timestamptz,
  status text check (status in ('open', 'full', 'closed')),
  duration_min integer,
  public_open_at timestamptz
);

-- 콜렉터 분기 1회 무료 방문권
create table visit_passes (
  id text primary key,
  subscription_id text not null references subscriptions(id),
  user_id uuid not null references users(id),
  room_id text not null references rooms(id),
  quarter text,
  used_booking_id text,
  expires_at timestamptz
);

-- 체험 예약
create table bookings (
  id text primary key,
  slot_id text not null references experience_slots(id),
  user_id uuid not null references users(id),
  headcount integer,
  amount integer,
  phone text,
  status text check (status in ('requested', 'confirmed', 'canceled', 'attended')),
  qr_code text,
  created_at timestamptz default now(),
  visit_pass_id text references visit_passes(id)
);

-- 판매 상품. 2단계
create table products (
  id text primary key,
  room_id text not null references rooms(id),
  kind text check (kind in ('item', 'drop', 'auction')),
  title text,
  price integer,
  stock integer,
  min_tier_level integer,
  sale_start_at timestamptz,
  image_url text,
  status text check (status in ('scheduled', 'on_sale', 'sold_out'))
);

-- 주문. 2단계
create table orders (
  id text primary key,
  user_id uuid not null references users(id),
  product_id text not null references products(id),
  quantity integer,
  amount integer,
  status text check (status in ('paid', 'shipped', 'delivered', 'refunded')),
  shipping jsonb,
  created_at timestamptz default now()
);

-- 결제 기록. 구독·예약·주문 공통
create table payments (
  id text primary key,
  user_id uuid not null references users(id),
  target_type text check (target_type in ('subscription', 'booking', 'order')),
  target_id text,
  amount integer,
  provider text check (provider in ('portone_toss', 'kakaopay', 'tosspay')),
  status text check (status in ('paid', 'failed', 'refunded')),
  paid_at timestamptz
);

-- 알림
create table notifications (
  id text primary key,
  user_id uuid not null references users(id),
  kind text check (kind in ('new_post', 'slot_open', 'booking', 'billing_notice', 'drop')),
  title text,
  link text,
  read boolean,
  created_at timestamptz default now()
);

-- 신고
create table reports (
  id text primary key,
  user_id uuid not null references users(id),
  target_type text check (target_type in ('post', 'comment', 'room')),
  target_id text,
  reason text,
  status text check (status in ('open', 'done')),
  created_at timestamptz default now()
);

alter table visit_passes add constraint visit_passes_used_booking_fk foreign key (used_booking_id) references bookings(id);

-- 행 단위 권한(RLS) 켜기. 정책은 아래 규칙을 보고 추가하세요.
alter table users enable row level security;
alter table rooms enable row level security;
alter table tiers enable row level security;
alter table follows enable row level security;
alter table subscriptions enable row level security;
alter table posts enable row level security;
alter table comments enable row level security;
alter table experiences enable row level security;
alter table experience_slots enable row level security;
alter table visit_passes enable row level security;
alter table bookings enable row level security;
alter table products enable row level security;
alter table orders enable row level security;
alter table payments enable row level security;
alter table notifications enable row level security;
alter table reports enable row level security;

/* 접근 규칙 (db_schema.json access_rules)
 - 로그인 없이 rooms, posts, experiences, experience_slots, products를 읽을 수 있음 (비로그인도 메이트와 같은 보기 범위)
 - follows·likes·comments·bookings·subscriptions·orders 쓰기는 로그인 필요. 비로그인이 누르면 로그인 안내 시트 후 원래 행동을 이어서 처리
 - 콜렉터 혜택(early_open_at 이전 예약, visit_passes 사용, 우선 구매·입찰)은 그 공간의 active 구독이 있을 때만
 - bookings.phone, experiences.address_private 는 본인과 공간 운영자만 조회
 - 체험 예약은 slot.status=open 이고 booked+headcount <= capacity 일 때만 확정 (트랜잭션)
 - 콜렉터 결제 7일 전 billing_notice 알림 필수 (전자상거래법 확인 필요)
*/

-- ===== supabase/migrations/0002_connect_site.sql =====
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

-- ===== supabase/seed.sql =====
-- 나들목 시연 데이터 (data/db_seed.json 에서 자동 생성: python tools/seed_to_sql.py)
-- 0001, 0002 다음에 실행합니다. 시드 회원 id는 md5('nadeulmok-seed:<id>')::uuid 로 바꿔 넣습니다.

insert into users (id, nickname, email, role, adult_verified, identity_verified, interests, created_at) values
  ('fd2e91d0-593a-c8b1-071a-73f781d5ad8a', '그림산책', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('d072161a-caeb-172b-9738-14bcb0aacaed', '서울탐방러', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('a71589ad-b213-d6e0-92ec-6f2534870398', '주말화실', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '캔버스덕후', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('9fd952ed-63db-4a40-b6fe-8982a81938f2', '골목수집가', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '색연필', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('a247861d-4398-e087-34c3-c6adbf36c839', '밤산책', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('9807093d-a046-5eca-544e-9af3efa41b77', '전시메이트', null, 'member', false, false, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('69dfb800-ac6b-0fbc-3e49-876b727fba5c', '한서윤', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('0fe33ef7-ca9f-330e-7473-3f8d32cde952', '윤도현', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('044b2d25-47f3-02cd-1d98-c1994757a36f', '박지안', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('1aa23535-88f7-906f-82b4-8eaddfe1366d', '이하람', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('e2fb0b1e-e530-56ba-a1b0-aca5fb29be8b', '최유진', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('bcc91307-147c-6c34-3759-cb1931403abe', '정민재', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('bfa1c34a-e5ce-3598-1ba0-9cd476fc2d52', '강소희', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('6d33668c-96fe-d1e0-8eb9-369800168385', '조은호', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('3126ea91-d3b9-5a27-14db-f2ecbb923b2a', '임채원', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('1cc13655-4702-60bb-2b04-2f8b02f86ef4', '신우진', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('897f6d87-62cd-9ceb-034d-4fda34f427b4', '오나연', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('4fd9fae7-4ed2-d5a2-70a1-8c0c1935ddfe', '배준혁', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('34ba5b21-b866-7c10-2454-fcddcfc160f3', '황다은', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('c4881dee-6e75-6788-bcbf-4b23bf650502', '서태윤', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('fc834430-38a2-2806-75da-d4b360415222', '문지우', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('7f55ef21-0937-4b70-8bd8-36763123fcae', '권하린', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('7515d478-cfe2-dccf-233f-9ecbb44c9459', '남궁현', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('29fda9d8-f4db-d4d6-38cc-9246e85d6ffd', '유승아', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('3e50f539-d8c4-c994-2d4a-21a17369073f', '장건우', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('d61768e5-f4ef-a6c6-2919-7349b63331df', '하예린', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('dbf282a8-768a-42e1-1ad0-d54d829b7d10', '송민호', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('8f8f8062-b385-350d-0bb5-f0da96e4421b', '김라온', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('d909bc83-4fcd-2b84-b086-e08d640e1ba1', '백시우', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('1f390613-78ac-03f8-d286-cf1b5422ec88', '노하은', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00'),
  ('642d3c94-deec-c42a-d075-4372e277b872', '진서준', null, 'host', false, true, '{}'::text[], '2026-12-01T10:00:00+09:00');

insert into rooms (id, type, host_user_id, slug, name, category, region, intro, story, tags, profile_image_url, cover_image_url, follower_count, subscriber_count, modules, status, is_example, genre_group, area, mood) values
  ('a01', 'artist', '69dfb800-ac6b-0fbc-3e49-876b727fba5c', 'a01', '한서윤', '유화', '서울 성수동', '성수동 낡은 공장 2층에서 도시의 빛을 그립니다.', '두꺼운 물감을 나이프로 쌓아 올려 저녁 햇빛이 벽에 닿는 순간을 표현합니다.', array['도시풍경', '빛', '나이프']::text[], '../assets/images/art/artist1.svg', '../assets/images/art/pilot-a01-studio.jpg', 371, 28, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '성수·을지로', array['따뜻한', '선명한']::text[]),
  ('a02', 'artist', '0fe33ef7-ca9f-330e-7473-3f8d32cde952', 'a02', '윤도현', '수묵화', '서울 서촌', '먹과 한지로 서촌 골목의 사계절을 기록합니다.', '직접 간 먹으로 번짐을 조절하며, 한 장을 완성하는 데 보통 일주일이 걸립니다.', array['수묵', '골목', '한지']::text[], '../assets/images/art/artist2.svg', '../assets/images/art/pilot-a02-studio.jpg', 610, 17, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '동양화·민화', '서촌·부암', array['여백 있는', '차분한']::text[]),
  ('a03', 'artist', '044b2d25-47f3-02cd-1d98-c1994757a36f', 'a03', '박지안', '아크릴', '서울 연남동', '연남동 반지하 작업실에서 밝은 색으로 일상을 그립니다.', '빠르게 마르는 아크릴로 하루에 한 점씩 작은 캔버스 연작을 만듭니다.', array['일상', '컬러', '연작']::text[], '../assets/images/art/artist3.svg', '../assets/images/art/pilot-a03-studio.jpg', 755, 19, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '마포·연희', array['생활 속', '선명한']::text[]),
  ('a04', 'artist', '1aa23535-88f7-906f-82b4-8eaddfe1366d', 'a04', '이하람', '추상화', '서울 을지로', '을지로 인쇄 골목의 소리와 리듬을 추상으로 옮깁니다.', '큰 캔버스를 바닥에 눕혀 몸 전체로 선을 긋는 방식으로 작업합니다.', array['추상', '대형', '리듬']::text[], '../assets/images/art/profile-a04.jpg', '../assets/images/art/space-a04-studio.jpg', 856, 22, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '추상·색면', '성수·을지로', array['선명한']::text[]),
  ('a05', 'artist', 'e2fb0b1e-e530-56ba-a1b0-aca5fb29be8b', 'a05', '최유진', '수채화', '서울 망원동', '망원 한강공원의 산책길을 수채로 그립니다.', '현장에서 스케치하고 작업실에서 물을 많이 쓰는 웻온웻 기법으로 완성합니다.', array['수채', '한강', '산책']::text[], '../assets/images/art/profile-a05.jpg', '../assets/images/art/space-a05-studio.jpg', 447, 11, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '수채·드로잉', '마포·연희', array['차분한', '생활 속']::text[]),
  ('a06', 'artist', 'bcc91307-147c-6c34-3759-cb1931403abe', 'a06', '정민재', '판화', '서울 문래동', '문래동 철공소 사이에서 목판화를 찍습니다.', '나무판을 직접 깎고 한 판에서 20장 한정으로 찍어냅니다.', array['목판화', '한정판', '공방']::text[], '../assets/images/art/profile-a06.jpg', '../assets/images/art/space-a06-studio.jpg', 309, 12, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '판화·팝아트', '문래·방배', array['따뜻한']::text[]),
  ('a07', 'artist', 'bfa1c34a-e5ce-3598-1ba0-9cd476fc2d52', 'a07', '강소희', '민화', '서울 북촌', '전통 민화를 오늘의 물건과 섞어 그립니다.', '호분과 석채를 직접 개어 쓰고, 책거리 그림에 현대 소품을 넣습니다.', array['민화', '전통', '책거리']::text[], '../assets/images/art/profile-a07.jpg', '../assets/images/art/space-a07-studio.jpg', 388, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '동양화·민화', '종로·북촌', array['선명한', '따뜻한']::text[]),
  ('a08', 'artist', '6d33668c-96fe-d1e0-8eb9-369800168385', 'a08', '조은호', '드로잉', '서울 해방촌', '해방촌 언덕에서 사람들의 얼굴을 드로잉합니다.', '연필과 목탄만 쓰며, 방문객을 모델로 15분 드로잉을 함께 합니다.', array['인물', '목탄', '드로잉']::text[], '../assets/images/art/profile-a08.jpg', '../assets/images/art/space-a08-studio.jpg', 539, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '수채·드로잉', '용산·한남', array['차분한']::text[]),
  ('a09', 'artist', '3126ea91-d3b9-5a27-14db-f2ecbb923b2a', 'a09', '임채원', '혼합매체', '서울 한남동', '버려진 천과 종이를 캔버스 위에 겹쳐 붙입니다.', '동네에서 모은 재료를 색별로 분류해 두고 콜라주와 페인팅을 섞습니다.', array['콜라주', '재활용', '질감']::text[], '../assets/images/art/profile-a09.jpg', '../assets/images/art/space-a09-studio.jpg', 594, 14, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '일러스트·혼합매체', '용산·한남', array['생활 속']::text[]),
  ('a10', 'artist', '1cc13655-4702-60bb-2b04-2f8b02f86ef4', 'a10', '신우진', '유화', '서울 성북동', '성북동 오래된 한옥 작업실에서 정물을 그립니다.', '같은 과일과 그릇을 계절마다 다시 그리며 빛의 변화를 비교합니다.', array['정물', '한옥', '고전기법']::text[], '../assets/images/art/profile-a10.jpg', '../assets/images/art/space-a10-studio.jpg', 265, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '성수·을지로', array['차분한', '따뜻한']::text[]),
  ('a11', 'artist', '897f6d87-62cd-9ceb-034d-4fda34f427b4', 'a11', '오나연', '일러스트', '서울 합정동', '그림책과 포스터를 그리는 일러스트레이터입니다.', '과슈로 원화를 그리고 디지털로 마무리하는 과정을 모두 공개합니다.', array['그림책', '과슈', '포스터']::text[], '../assets/images/art/profile-a11.jpg', '../assets/images/art/space-a11-studio.jpg', 214, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '일러스트·혼합매체', '마포·연희', array['따뜻한', '선명한']::text[]),
  ('a12', 'artist', '4fd9fae7-4ed2-d5a2-70a1-8c0c1935ddfe', 'a12', '배준혁', '풍경화', '서울 부암동', '인왕산과 북악산 능선을 매일 같은 자리에서 그립니다.', '작업실 창가에 이젤을 고정해 두고 아침마다 30분씩 그립니다.', array['산', '풍경', '매일']::text[], '../assets/images/art/profile-a12.jpg', '../assets/images/art/space-a12-studio.jpg', 597, 11, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '서촌·부암', array['여백 있는', '차분한']::text[]),
  ('a13', 'artist', '34ba5b21-b866-7c10-2454-fcddcfc160f3', 'a13', '황다은', '색면회화', '서울 상수동', '색 두세 개만으로 감정을 전하는 그림을 그립니다.', '얇은 물감 층을 스무 번 넘게 겹쳐 색의 깊이를 만듭니다.', array['색면', '미니멀', '레이어']::text[], '../assets/images/art/profile-a13.jpg', '../assets/images/art/space-a13-studio.jpg', 83, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '추상·색면', '마포·연희', array['여백 있는']::text[]),
  ('a14', 'artist', 'c4881dee-6e75-6788-bcbf-4b23bf650502', 'a14', '서태윤', '수묵채색화', '서울 삼청동', '삼청동 작은 화실에서 꽃과 새를 그립니다.', '전통 화조화 기법에 은은한 채색을 더합니다. 붓을 직접 고르는 법도 알려 줍니다.', array['화조', '채색', '붓']::text[], '../assets/images/art/profile-a14.jpg', '../assets/images/art/space-a14-studio.jpg', 727, 21, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '동양화·민화', '종로·북촌', array['선명한', '여백 있는']::text[]),
  ('a15', 'artist', 'fc834430-38a2-2806-75da-d4b360415222', 'a15', '문지우', '오일파스텔', '서울 연희동', '연희동 주택가 골목과 고양이를 오일파스텔로 그립니다.', '손가락으로 문질러 색을 섞고, 종이 위에 바로 그립니다.', array['오일파스텔', '고양이', '동네']::text[], '../assets/images/art/profile-a15.jpg', '../assets/images/art/space-a15-studio.jpg', 366, 10, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '수채·드로잉', '마포·연희', array['따뜻한', '생활 속']::text[]),
  ('a16', 'artist', '7f55ef21-0937-4b70-8bd8-36763123fcae', 'a16', '권하린', '인물화', '서울 이태원', '이태원에서 만난 다양한 사람들의 초상을 그립니다.', '사진 없이 실제 모델과 세 번 만나 대화하며 초상을 완성합니다.', array['초상', '다양성', '대화']::text[], '../assets/images/art/profile-a16.jpg', '../assets/images/art/space-a16-studio.jpg', 316, 13, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '용산·한남', array['따뜻한']::text[]),
  ('a17', 'artist', '7515d478-cfe2-dccf-233f-9ecbb44c9459', 'a17', '남궁현', '도시스케치', '서울 익선동', '익선동 한옥 지붕과 골목을 펜으로 기록합니다.', '만년필과 수채를 들고 매주 다른 골목에서 스케치합니다.', array['어반스케치', '펜', '한옥']::text[], '../assets/images/art/profile-a17.jpg', '../assets/images/art/space-a17-studio.jpg', 504, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '수채·드로잉', '종로·북촌', array['생활 속']::text[]),
  ('a18', 'artist', '29fda9d8-f4db-d4d6-38cc-9246e85d6ffd', 'a18', '유승아', '실크스크린', '서울 창신동', '창신동 봉제 골목에서 실크스크린 포스터를 만듭니다.', '한 색씩 판을 바꿔 찍으며, 방문객이 직접 한 장 찍어 볼 수 있습니다.', array['실크스크린', '포스터', '체험']::text[], '../assets/images/art/profile-a18.jpg', '../assets/images/art/space-a18-studio.jpg', 296, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '판화·팝아트', '종로·북촌', array['선명한']::text[]),
  ('a19', 'artist', '3e50f539-d8c4-c994-2d4a-21a17369073f', 'a19', '장건우', '대형회화', '서울 평창동', '높은 천장 작업실에서 3미터 넘는 그림을 그립니다.', '사다리와 긴 붓을 써서 몇 달에 걸쳐 한 작품을 완성합니다.', array['대형', '천장고', '장기작업']::text[], '../assets/images/art/profile-a19.jpg', '../assets/images/art/space-a19-studio.jpg', 54, 12, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '서촌·부암', array['여백 있는']::text[]),
  ('a20', 'artist', 'd61768e5-f4ef-a6c6-2919-7349b63331df', 'a20', '하예린', '템페라', '서울 후암동', '달걀 템페라로 작고 섬세한 그림을 그립니다.', '노른자와 안료를 섞는 전통 방식 그대로 물감을 만듭니다.', array['템페라', '세밀화', '전통재료']::text[], '../assets/images/art/profile-a20.jpg', '../assets/images/art/space-a20-studio.jpg', 356, 23, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '용산·한남', array['차분한']::text[]),
  ('a21', 'artist', 'dbf282a8-768a-42e1-1ad0-d54d829b7d10', 'a21', '송민호', '팝아트', '서울 신당동', '신당동 시장 간판과 음식을 밝은 팝아트로 그립니다.', '아크릴과 스프레이를 섞고, 시장 상인들과 함께 주제를 고릅니다.', array['팝아트', '시장', '간판']::text[], '../assets/images/art/profile-a21.jpg', '../assets/images/art/space-a21-studio.jpg', 126, 13, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '판화·팝아트', '성수·을지로', array['선명한', '생활 속']::text[]),
  ('a22', 'artist', '8f8f8062-b385-350d-0bb5-f0da96e4421b', 'a22', '김라온', '디지털페인팅', '서울 성수동', '태블릿으로 그린 그림을 큰 프린트로 완성합니다.', '작업 과정을 화면에 띄워 보여 주며, 레이어 하나하나를 설명합니다.', array['디지털', '프린트', '과정공개']::text[], '../assets/images/art/profile-a22.jpg', '../assets/images/art/space-a22-studio.jpg', 611, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '일러스트·혼합매체', '성수·을지로', array['선명한']::text[]),
  ('a23', 'artist', 'd909bc83-4fcd-2b84-b086-e08d640e1ba1', 'a23', '백시우', '자연화', '서울 방배동', '서래마을 근처 작업실에서 식물과 숲을 그립니다.', '직접 키우는 식물 서른여 종을 관찰하며 세밀하게 그립니다.', array['식물', '보태니컬', '관찰']::text[], '../assets/images/art/profile-a23.jpg', '../assets/images/art/space-a23-studio.jpg', 530, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '수채·드로잉', '문래·방배', array['차분한', '생활 속']::text[]),
  ('a24', 'artist', '1f390613-78ac-03f8-d286-cf1b5422ec88', 'a24', '노하은', '도자회화', '서울 혜화동', '도자기 위에 그림을 그리는 화가입니다.', '초벌 도자기에 안료로 그리고 가마에서 구워 완성합니다.', array['도자', '가마', '생활그림']::text[], '../assets/images/art/profile-a24.jpg', '../assets/images/art/space-a24-studio.jpg', 517, 11, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '일러스트·혼합매체', '종로·북촌', array['생활 속', '따뜻한']::text[]),
  ('a25', 'artist', '642d3c94-deec-c42a-d075-4372e277b872', 'a25', '진서준', '야경화', '서울 망원동', '밤의 서울을 어두운 색으로 그리는 야경 화가입니다.', '밤에만 작업하며, 검은 바탕 위에 불빛을 한 점씩 올립니다.', array['야경', '밤', '어둠']::text[], '../assets/images/art/profile-a25.jpg', '../assets/images/art/space-a25-studio.jpg', 549, 30, array['feed', 'membership', 'experience', 'store']::text[], 'open', true, '회화', '마포·연희', array['차분한', '여백 있는']::text[]),
  ('r-place-01', 'place', null, 'example-winery', '예시 와이너리 (준비 중)', '와이너리', '경북 영천', '포도밭에서 병입까지, 한 해의 양조 일지를 나눕니다.', '3단계 장소형 공간 예시. 주류 규제로 택배 없이 매장 픽업형.', array['와인', '포도밭']::text[], '../assets/images/art/winery.svg', '../assets/images/art/vineyard.svg', 0, 0, array['feed', 'membership', 'experience', 'pickup_club']::text[], 'coming_soon', true, null, null, null),
  ('r-brand-01', 'brand', null, 'example-brand', '예시 화방 브랜드 (준비 중)', '브랜드', '서울 을지로', '작가들이 쓰는 물감과 종이를 먼저 소개합니다.', '3단계 브랜드형 공간 예시.', array['화방', '한정판']::text[], '../assets/images/art/brand.svg', '../assets/images/art/brandcover.svg', 0, 0, array['feed', 'membership', 'store']::text[], 'coming_soon', true, null, null, null);

insert into tiers (id, room_id, level, name, price_monthly, price_yearly, capacity, benefits, is_recommended) values
  ('a01-t1', 'a01', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a02-t1', 'a02', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a03-t1', 'a03', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a04-t1', 'a04', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a05-t1', 'a05', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a06-t1', 'a06', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a07-t1', 'a07', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a08-t1', 'a08', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a09-t1', 'a09', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a10-t1', 'a10', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a11-t1', 'a11', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a12-t1', 'a12', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a13-t1', 'a13', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a14-t1', 'a14', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a15-t1', 'a15', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a16-t1', 'a16', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a17-t1', 'a17', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a18-t1', 'a18', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a19-t1', 'a19', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a20-t1', 'a20', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a21-t1', 'a21', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a22-t1', 'a22', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a23-t1', 'a23', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a24-t1', 'a24', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true),
  ('a25-t1', 'a25', 1, '콜렉터', 19000, 190000, 30, array['방문권: 회차 3일 먼저 예약', '분기 1회 작업실 무료 방문', '신작·경매 우선권']::text[], true);

insert into follows (user_id, room_id, created_at) values
  ('fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'a01', '2026-12-05T10:00:00+09:00'),
  ('d072161a-caeb-172b-9738-14bcb0aacaed', 'a02', '2026-12-05T10:00:00+09:00'),
  ('a71589ad-b213-d6e0-92ec-6f2534870398', 'a03', '2026-12-05T10:00:00+09:00'),
  ('c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', 'a04', '2026-12-05T10:00:00+09:00'),
  ('9fd952ed-63db-4a40-b6fe-8982a81938f2', 'a05', '2026-12-05T10:00:00+09:00'),
  ('e233585d-7cb3-79e7-d8ae-0a0f47300a8d', 'a06', '2026-12-05T10:00:00+09:00'),
  ('a247861d-4398-e087-34c3-c6adbf36c839', 'a07', '2026-12-05T10:00:00+09:00'),
  ('9807093d-a046-5eca-544e-9af3efa41b77', 'a08', '2026-12-05T10:00:00+09:00'),
  ('fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'a09', '2026-12-05T10:00:00+09:00'),
  ('d072161a-caeb-172b-9738-14bcb0aacaed', 'a10', '2026-12-05T10:00:00+09:00'),
  ('a71589ad-b213-d6e0-92ec-6f2534870398', 'a11', '2026-12-05T10:00:00+09:00'),
  ('c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', 'a12', '2026-12-05T10:00:00+09:00'),
  ('9fd952ed-63db-4a40-b6fe-8982a81938f2', 'a13', '2026-12-05T10:00:00+09:00'),
  ('e233585d-7cb3-79e7-d8ae-0a0f47300a8d', 'a14', '2026-12-05T10:00:00+09:00'),
  ('a247861d-4398-e087-34c3-c6adbf36c839', 'a15', '2026-12-05T10:00:00+09:00'),
  ('9807093d-a046-5eca-544e-9af3efa41b77', 'a16', '2026-12-05T10:00:00+09:00'),
  ('fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'a17', '2026-12-05T10:00:00+09:00'),
  ('d072161a-caeb-172b-9738-14bcb0aacaed', 'a18', '2026-12-05T10:00:00+09:00'),
  ('a71589ad-b213-d6e0-92ec-6f2534870398', 'a19', '2026-12-05T10:00:00+09:00'),
  ('c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', 'a20', '2026-12-05T10:00:00+09:00'),
  ('9fd952ed-63db-4a40-b6fe-8982a81938f2', 'a21', '2026-12-05T10:00:00+09:00'),
  ('e233585d-7cb3-79e7-d8ae-0a0f47300a8d', 'a22', '2026-12-05T10:00:00+09:00'),
  ('a247861d-4398-e087-34c3-c6adbf36c839', 'a23', '2026-12-05T10:00:00+09:00'),
  ('9807093d-a046-5eca-544e-9af3efa41b77', 'a24', '2026-12-05T10:00:00+09:00'),
  ('fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'a25', '2026-12-05T10:00:00+09:00'),
  ('d072161a-caeb-172b-9738-14bcb0aacaed', 'a01', '2026-12-05T10:00:00+09:00'),
  ('a71589ad-b213-d6e0-92ec-6f2534870398', 'a02', '2026-12-05T10:00:00+09:00'),
  ('c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', 'a03', '2026-12-05T10:00:00+09:00'),
  ('9fd952ed-63db-4a40-b6fe-8982a81938f2', 'a04', '2026-12-05T10:00:00+09:00'),
  ('e233585d-7cb3-79e7-d8ae-0a0f47300a8d', 'a05', '2026-12-05T10:00:00+09:00'),
  ('fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'a04', '2026-12-05T10:00:00+09:00');

insert into subscriptions (id, user_id, room_id, tier_id, billing_cycle, status, started_at, next_billing_at, billing_key_ref) values
  ('sub001', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'a04', 'a04-t1', 'monthly', 'active', '2026-12-10T10:00:00+09:00', '2027-01-10T10:00:00+09:00', 'demo'),
  ('sub002', 'd072161a-caeb-172b-9738-14bcb0aacaed', 'a02', 'a02-t1', 'yearly', 'active', '2026-12-03T10:00:00+09:00', '2027-12-03T10:00:00+09:00', 'demo'),
  ('sub003', 'a71589ad-b213-d6e0-92ec-6f2534870398', 'a01', 'a01-t1', 'monthly', 'active', '2026-12-04T10:00:00+09:00', '2027-01-04T10:00:00+09:00', 'demo');

insert into posts (id, room_id, type, min_tier_level, title, content, media, like_count, comment_count, created_at) values
  ('p001', 'a01', 'photo', 0, '', '요즘 작업 중인 그림이에요. 두꺼운 물감을 나이프로 쌓아 올려 저녁 햇빛이 벽에 닿는 순간을 표현합니다.', '[{"kind": "image", "url": "../assets/images/art/pilot-a01-art.jpg"}]'::jsonb, 75, 2, '2026-12-07T19:00:00+09:00'),
  ('p002', 'a01', 'schedule', 0, '', '1월 13일에 작업실을 엽니다. 성수동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/pilot-a01-studio.jpg"}]'::jsonb, 18, 2, '2026-12-05T10:00:00+09:00'),
  ('p003', 'a02', 'photo', 0, '', '요즘 작업 중인 그림이에요. 직접 간 먹으로 번짐을 조절하며, 한 장을 완성하는 데 보통 일주일이 걸립니다.', '[{"kind": "image", "url": "../assets/images/art/pilot-a02-art.jpg"}]'::jsonb, 31, 1, '2026-12-05T15:00:00+09:00'),
  ('p004', 'a02', 'schedule', 0, '작업 과정 기록', '1월 13일에 작업실을 엽니다. 서촌 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/pilot-a02-studio.jpg"}]'::jsonb, 77, 1, '2026-12-06T17:00:00+09:00'),
  ('p005', 'a03', 'photo', 0, '', '요즘 작업 중인 그림이에요. 빠르게 마르는 아크릴로 하루에 한 점씩 작은 캔버스 연작을 만듭니다.', '[{"kind": "image", "url": "../assets/images/art/pilot-a03-art.jpg"}]'::jsonb, 10, 2, '2026-12-02T18:00:00+09:00'),
  ('p006', 'a03', 'schedule', 0, '', '1월 16일에 작업실을 엽니다. 연남동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/pilot-a03-studio.jpg"}]'::jsonb, 76, 2, '2026-12-07T17:00:00+09:00'),
  ('p007', 'a04', 'photo', 0, '', '요즘 작업 중인 그림이에요. 큰 캔버스를 바닥에 눕혀 몸 전체로 선을 긋는 방식으로 작업합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a04-art.jpg"}]'::jsonb, 77, 1, '2026-12-02T10:00:00+09:00'),
  ('p008', 'a04', 'schedule', 0, '작업 과정 기록', '1월 23일에 작업실을 엽니다. 을지로 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a04-studio.jpg"}]'::jsonb, 53, 1, '2026-12-07T16:00:00+09:00'),
  ('p009', 'a05', 'photo', 0, '', '요즘 작업 중인 그림이에요. 현장에서 스케치하고 작업실에서 물을 많이 쓰는 웻온웻 기법으로 완성합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a05-art.jpg"}]'::jsonb, 9, 2, '2026-12-08T10:00:00+09:00'),
  ('p010', 'a05', 'schedule', 0, '', '1월 21일에 작업실을 엽니다. 망원동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a05-studio.jpg"}]'::jsonb, 31, 0, '2026-12-06T16:00:00+09:00'),
  ('p011', 'a06', 'photo', 0, '', '요즘 작업 중인 그림이에요. 나무판을 직접 깎고 한 판에서 20장 한정으로 찍어냅니다.', '[{"kind": "image", "url": "../assets/images/art/space-a06-art.jpg"}]'::jsonb, 8, 0, '2026-12-01T11:00:00+09:00'),
  ('p012', 'a06', 'schedule', 0, '작업 과정 기록', '1월 18일에 작업실을 엽니다. 문래동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a06-studio.jpg"}]'::jsonb, 74, 1, '2026-12-08T17:00:00+09:00'),
  ('p013', 'a07', 'photo', 0, '', '요즘 작업 중인 그림이에요. 호분과 석채를 직접 개어 쓰고, 책거리 그림에 현대 소품을 넣습니다.', '[{"kind": "image", "url": "../assets/images/art/space-a07-art.jpg"}]'::jsonb, 20, 0, '2026-12-01T10:00:00+09:00'),
  ('p014', 'a07', 'schedule', 0, '', '1월 28일에 작업실을 엽니다. 북촌 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a07-studio.jpg"}]'::jsonb, 40, 0, '2026-12-05T18:00:00+09:00'),
  ('p015', 'a08', 'photo', 0, '', '요즘 작업 중인 그림이에요. 연필과 목탄만 쓰며, 방문객을 모델로 15분 드로잉을 함께 합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a08-art.jpg"}]'::jsonb, 56, 2, '2026-12-08T16:00:00+09:00'),
  ('p016', 'a08', 'schedule', 0, '작업 과정 기록', '1월 23일에 작업실을 엽니다. 해방촌 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a08-studio.jpg"}]'::jsonb, 21, 1, '2026-12-07T10:00:00+09:00'),
  ('p017', 'a09', 'photo', 0, '', '요즘 작업 중인 그림이에요. 동네에서 모은 재료를 색별로 분류해 두고 콜라주와 페인팅을 섞습니다.', '[{"kind": "image", "url": "../assets/images/art/space-a09-art.jpg"}]'::jsonb, 72, 2, '2026-12-06T19:00:00+09:00'),
  ('p018', 'a09', 'schedule', 0, '', '1월 25일에 작업실을 엽니다. 한남동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a09-studio.jpg"}]'::jsonb, 18, 0, '2026-12-06T18:00:00+09:00'),
  ('p019', 'a10', 'photo', 0, '', '요즘 작업 중인 그림이에요. 같은 과일과 그릇을 계절마다 다시 그리며 빛의 변화를 비교합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a10-art.jpg"}]'::jsonb, 76, 2, '2026-12-04T16:00:00+09:00'),
  ('p020', 'a10', 'schedule', 0, '작업 과정 기록', '1월 12일에 작업실을 엽니다. 성북동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a10-studio.jpg"}]'::jsonb, 42, 1, '2026-12-06T14:00:00+09:00'),
  ('p021', 'a11', 'photo', 0, '', '요즘 작업 중인 그림이에요. 과슈로 원화를 그리고 디지털로 마무리하는 과정을 모두 공개합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a11-art.jpg"}]'::jsonb, 74, 1, '2026-12-01T11:00:00+09:00'),
  ('p022', 'a11', 'schedule', 0, '', '1월 13일에 작업실을 엽니다. 합정동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a11-studio.jpg"}]'::jsonb, 26, 2, '2026-12-09T16:00:00+09:00'),
  ('p023', 'a12', 'photo', 0, '', '요즘 작업 중인 그림이에요. 작업실 창가에 이젤을 고정해 두고 아침마다 30분씩 그립니다.', '[{"kind": "image", "url": "../assets/images/art/space-a12-art.jpg"}]'::jsonb, 16, 2, '2026-12-03T09:00:00+09:00'),
  ('p024', 'a12', 'schedule', 0, '작업 과정 기록', '1월 22일에 작업실을 엽니다. 부암동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a12-studio.jpg"}]'::jsonb, 77, 2, '2026-12-10T14:00:00+09:00'),
  ('p025', 'a13', 'photo', 0, '', '요즘 작업 중인 그림이에요. 얇은 물감 층을 스무 번 넘게 겹쳐 색의 깊이를 만듭니다.', '[{"kind": "image", "url": "../assets/images/art/space-a13-art.jpg"}]'::jsonb, 76, 1, '2026-12-09T16:00:00+09:00'),
  ('p026', 'a13', 'schedule', 0, '', '1월 12일에 작업실을 엽니다. 상수동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a13-studio.jpg"}]'::jsonb, 27, 0, '2026-12-09T09:00:00+09:00'),
  ('p027', 'a14', 'photo', 0, '', '요즘 작업 중인 그림이에요. 전통 화조화 기법에 은은한 채색을 더합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a14-art.jpg"}]'::jsonb, 50, 2, '2026-12-07T10:00:00+09:00'),
  ('p028', 'a14', 'schedule', 0, '작업 과정 기록', '1월 16일에 작업실을 엽니다. 삼청동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a14-studio.jpg"}]'::jsonb, 15, 1, '2026-12-06T19:00:00+09:00'),
  ('p029', 'a15', 'photo', 0, '', '요즘 작업 중인 그림이에요. 손가락으로 문질러 색을 섞고, 종이 위에 바로 그립니다.', '[{"kind": "image", "url": "../assets/images/art/space-a15-art.jpg"}]'::jsonb, 73, 0, '2026-12-06T09:00:00+09:00'),
  ('p030', 'a15', 'schedule', 0, '', '1월 11일에 작업실을 엽니다. 연희동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a15-studio.jpg"}]'::jsonb, 11, 0, '2026-12-07T17:00:00+09:00'),
  ('p031', 'a16', 'photo', 0, '', '요즘 작업 중인 그림이에요. 사진 없이 실제 모델과 세 번 만나 대화하며 초상을 완성합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a16-art.jpg"}]'::jsonb, 75, 0, '2026-12-07T19:00:00+09:00'),
  ('p032', 'a16', 'schedule', 0, '작업 과정 기록', '1월 13일에 작업실을 엽니다. 이태원 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a16-studio.jpg"}]'::jsonb, 10, 2, '2026-12-07T15:00:00+09:00'),
  ('p033', 'a17', 'photo', 0, '', '요즘 작업 중인 그림이에요. 만년필과 수채를 들고 매주 다른 골목에서 스케치합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a17-art.jpg"}]'::jsonb, 29, 1, '2026-12-06T17:00:00+09:00'),
  ('p034', 'a17', 'schedule', 0, '', '1월 9일에 작업실을 엽니다. 익선동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a17-studio.jpg"}]'::jsonb, 66, 2, '2026-12-08T13:00:00+09:00'),
  ('p035', 'a18', 'photo', 0, '', '요즘 작업 중인 그림이에요. 한 색씩 판을 바꿔 찍으며, 방문객이 직접 한 장 찍어 볼 수 있습니다.', '[{"kind": "image", "url": "../assets/images/art/space-a18-art.jpg"}]'::jsonb, 71, 1, '2026-12-01T09:00:00+09:00'),
  ('p036', 'a18', 'schedule', 0, '작업 과정 기록', '1월 10일에 작업실을 엽니다. 창신동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a18-studio.jpg"}]'::jsonb, 57, 0, '2026-12-10T17:00:00+09:00'),
  ('p037', 'a19', 'photo', 0, '', '요즘 작업 중인 그림이에요. 사다리와 긴 붓을 써서 몇 달에 걸쳐 한 작품을 완성합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a19-art.jpg"}]'::jsonb, 43, 1, '2026-12-05T15:00:00+09:00'),
  ('p038', 'a19', 'schedule', 0, '', '1월 11일에 작업실을 엽니다. 평창동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a19-studio.jpg"}]'::jsonb, 62, 0, '2026-12-06T09:00:00+09:00'),
  ('p039', 'a20', 'photo', 0, '', '요즘 작업 중인 그림이에요. 노른자와 안료를 섞는 전통 방식 그대로 물감을 만듭니다.', '[{"kind": "image", "url": "../assets/images/art/space-a20-art.jpg"}]'::jsonb, 77, 0, '2026-12-06T11:00:00+09:00'),
  ('p040', 'a20', 'schedule', 0, '작업 과정 기록', '1월 15일에 작업실을 엽니다. 후암동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a20-studio.jpg"}]'::jsonb, 61, 1, '2026-12-05T14:00:00+09:00'),
  ('p041', 'a21', 'photo', 0, '', '요즘 작업 중인 그림이에요. 아크릴과 스프레이를 섞고, 시장 상인들과 함께 주제를 고릅니다.', '[{"kind": "image", "url": "../assets/images/art/space-a21-art.jpg"}]'::jsonb, 49, 0, '2026-12-09T21:00:00+09:00'),
  ('p042', 'a21', 'schedule', 0, '', '1월 27일에 작업실을 엽니다. 신당동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a21-studio.jpg"}]'::jsonb, 41, 2, '2026-12-06T19:00:00+09:00'),
  ('p043', 'a22', 'photo', 0, '', '요즘 작업 중인 그림이에요. 작업 과정을 화면에 띄워 보여 주며, 레이어 하나하나를 설명합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a22-art.jpg"}]'::jsonb, 34, 0, '2026-12-01T19:00:00+09:00'),
  ('p044', 'a22', 'schedule', 0, '작업 과정 기록', '1월 10일에 작업실을 엽니다. 성수동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a22-studio.jpg"}]'::jsonb, 26, 2, '2026-12-09T19:00:00+09:00'),
  ('p045', 'a23', 'photo', 0, '', '요즘 작업 중인 그림이에요. 직접 키우는 식물 서른여 종을 관찰하며 세밀하게 그립니다.', '[{"kind": "image", "url": "../assets/images/art/space-a23-art.jpg"}]'::jsonb, 34, 2, '2026-12-01T18:00:00+09:00'),
  ('p046', 'a23', 'schedule', 0, '', '1월 18일에 작업실을 엽니다. 방배동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a23-studio.jpg"}]'::jsonb, 13, 1, '2026-12-10T19:00:00+09:00'),
  ('p047', 'a24', 'photo', 0, '', '요즘 작업 중인 그림이에요. 초벌 도자기에 안료로 그리고 가마에서 구워 완성합니다.', '[{"kind": "image", "url": "../assets/images/art/space-a24-art.jpg"}]'::jsonb, 76, 0, '2026-12-09T12:00:00+09:00'),
  ('p048', 'a24', 'schedule', 0, '작업 과정 기록', '1월 12일에 작업실을 엽니다. 혜화동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a24-studio.jpg"}]'::jsonb, 41, 2, '2026-12-07T10:00:00+09:00'),
  ('p049', 'a25', 'photo', 0, '', '요즘 작업 중인 그림이에요. 밤에만 작업하며, 검은 바탕 위에 불빛을 한 점씩 올립니다.', '[{"kind": "image", "url": "../assets/images/art/space-a25-art.jpg"}]'::jsonb, 70, 0, '2026-12-07T09:00:00+09:00'),
  ('p050', 'a25', 'schedule', 0, '', '1월 24일에 작업실을 엽니다. 망원동 작업실에서 작업 과정을 직접 보여 드릴게요.', '[{"kind": "image", "url": "../assets/images/art/space-a25-studio.jpg"}]'::jsonb, 66, 0, '2026-12-06T09:00:00+09:00');

insert into comments (id, post_id, user_id, content, is_host_reply, created_at) values
  ('c001', 'p001', 'd072161a-caeb-172b-9738-14bcb0aacaed', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c002', 'p001', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c003', 'p002', 'a247861d-4398-e087-34c3-c6adbf36c839', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c004', 'p002', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c005', 'p003', '9807093d-a046-5eca-544e-9af3efa41b77', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c006', 'p004', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c007', 'p005', 'd072161a-caeb-172b-9738-14bcb0aacaed', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c008', 'p005', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c009', 'p006', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c010', 'p006', '9807093d-a046-5eca-544e-9af3efa41b77', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c011', 'p007', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c012', 'p008', 'a71589ad-b213-d6e0-92ec-6f2534870398', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c013', 'p009', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c014', 'p009', '9807093d-a046-5eca-544e-9af3efa41b77', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c015', 'p012', 'a71589ad-b213-d6e0-92ec-6f2534870398', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c016', 'p015', 'd072161a-caeb-172b-9738-14bcb0aacaed', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c017', 'p015', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c018', 'p016', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c019', 'p017', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '작업실 분위기가 궁금했어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c020', 'p017', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c021', 'p019', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c022', 'p019', 'a247861d-4398-e087-34c3-c6adbf36c839', '작업실 분위기가 궁금했어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c023', 'p020', 'd072161a-caeb-172b-9738-14bcb0aacaed', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c024', 'p021', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c025', 'p022', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c026', 'p022', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c027', 'p023', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c028', 'p023', '9807093d-a046-5eca-544e-9af3efa41b77', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c029', 'p024', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c030', 'p024', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c031', 'p025', '9807093d-a046-5eca-544e-9af3efa41b77', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c032', 'p027', 'a247861d-4398-e087-34c3-c6adbf36c839', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c033', 'p027', 'a247861d-4398-e087-34c3-c6adbf36c839', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c034', 'p028', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c035', 'p032', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c036', 'p032', '9fd952ed-63db-4a40-b6fe-8982a81938f2', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c037', 'p033', '9807093d-a046-5eca-544e-9af3efa41b77', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c038', 'p034', 'a71589ad-b213-d6e0-92ec-6f2534870398', '색감이 정말 좋네요.', false, '2026-12-10T10:00:00+09:00'),
  ('c039', 'p034', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c040', 'p035', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c041', 'p037', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c042', 'p040', '9fd952ed-63db-4a40-b6fe-8982a81938f2', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00'),
  ('c043', 'p042', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c044', 'p042', 'a247861d-4398-e087-34c3-c6adbf36c839', '작업실 분위기가 궁금했어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c045', 'p044', '9807093d-a046-5eca-544e-9af3efa41b77', '작업실 분위기가 궁금했어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c046', 'p044', 'a247861d-4398-e087-34c3-c6adbf36c839', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c047', 'p045', 'c523d3d3-2bf4-e447-8168-b5dea8ac2a1f', '작업실 분위기가 궁금했어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c048', 'p045', '9fd952ed-63db-4a40-b6fe-8982a81938f2', '지난번 방문 정말 좋았어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c049', 'p046', '9807093d-a046-5eca-544e-9af3efa41b77', '작업실 분위기가 궁금했어요.', false, '2026-12-10T10:00:00+09:00'),
  ('c050', 'p048', '9fd952ed-63db-4a40-b6fe-8982a81938f2', '작업 과정이 너무 궁금해요!', false, '2026-12-10T10:00:00+09:00'),
  ('c051', 'p048', 'e233585d-7cb3-79e7-d8ae-0a0f47300a8d', '이번 방문 꼭 신청할게요.', false, '2026-12-10T10:00:00+09:00');

insert into experiences (id, room_id, kind, title, area, address_private, duration_min, min_tier_level, description, cancel_policy) values
  ('a01-e1', 'a01', 'studio_visit', '한서윤 작업실 산책', '서울 성수동', '예약 확정 후 공개 (예시)', 120, 0, '두꺼운 물감을 나이프로 쌓아 올려 저녁 햇빛이 벽에 닿는 순간을 표현합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a02-e1', 'a02', 'studio_visit', '윤도현 작업실 산책', '서울 서촌', '예약 확정 후 공개 (예시)', 120, 0, '직접 간 먹으로 번짐을 조절하며, 한 장을 완성하는 데 보통 일주일이 걸립니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a03-e1', 'a03', 'studio_visit', '박지안 작업실 산책', '서울 연남동', '예약 확정 후 공개 (예시)', 120, 0, '빠르게 마르는 아크릴로 하루에 한 점씩 작은 캔버스 연작을 만듭니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a04-e1', 'a04', 'studio_visit', '이하람 작업실 산책', '서울 을지로', '예약 확정 후 공개 (예시)', 120, 0, '큰 캔버스를 바닥에 눕혀 몸 전체로 선을 긋는 방식으로 작업합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a05-e1', 'a05', 'studio_visit', '최유진 작업실 산책', '서울 망원동', '예약 확정 후 공개 (예시)', 120, 0, '현장에서 스케치하고 작업실에서 물을 많이 쓰는 웻온웻 기법으로 완성합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a06-e1', 'a06', 'studio_visit', '정민재 작업실 산책', '서울 문래동', '예약 확정 후 공개 (예시)', 120, 0, '나무판을 직접 깎고 한 판에서 20장 한정으로 찍어냅니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a07-e1', 'a07', 'studio_visit', '강소희 작업실 산책', '서울 북촌', '예약 확정 후 공개 (예시)', 120, 0, '호분과 석채를 직접 개어 쓰고, 책거리 그림에 현대 소품을 넣습니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a08-e1', 'a08', 'studio_visit', '조은호 작업실 산책', '서울 해방촌', '예약 확정 후 공개 (예시)', 120, 0, '연필과 목탄만 쓰며, 방문객을 모델로 15분 드로잉을 함께 합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a09-e1', 'a09', 'studio_visit', '임채원 작업실 산책', '서울 한남동', '예약 확정 후 공개 (예시)', 120, 0, '동네에서 모은 재료를 색별로 분류해 두고 콜라주와 페인팅을 섞습니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a10-e1', 'a10', 'studio_visit', '신우진 작업실 산책', '서울 성북동', '예약 확정 후 공개 (예시)', 120, 0, '같은 과일과 그릇을 계절마다 다시 그리며 빛의 변화를 비교합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a11-e1', 'a11', 'studio_visit', '오나연 작업실 산책', '서울 합정동', '예약 확정 후 공개 (예시)', 120, 0, '과슈로 원화를 그리고 디지털로 마무리하는 과정을 모두 공개합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a12-e1', 'a12', 'studio_visit', '배준혁 작업실 산책', '서울 부암동', '예약 확정 후 공개 (예시)', 120, 0, '작업실 창가에 이젤을 고정해 두고 아침마다 30분씩 그립니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a13-e1', 'a13', 'studio_visit', '황다은 작업실 산책', '서울 상수동', '예약 확정 후 공개 (예시)', 120, 0, '얇은 물감 층을 스무 번 넘게 겹쳐 색의 깊이를 만듭니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a14-e1', 'a14', 'studio_visit', '서태윤 작업실 산책', '서울 삼청동', '예약 확정 후 공개 (예시)', 120, 0, '전통 화조화 기법에 은은한 채색을 더합니다. 붓을 직접 고르는 법도 알려 줍니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a15-e1', 'a15', 'studio_visit', '문지우 작업실 산책', '서울 연희동', '예약 확정 후 공개 (예시)', 120, 0, '손가락으로 문질러 색을 섞고, 종이 위에 바로 그립니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a16-e1', 'a16', 'studio_visit', '권하린 작업실 산책', '서울 이태원', '예약 확정 후 공개 (예시)', 120, 0, '사진 없이 실제 모델과 세 번 만나 대화하며 초상을 완성합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a17-e1', 'a17', 'studio_visit', '남궁현 작업실 산책', '서울 익선동', '예약 확정 후 공개 (예시)', 120, 0, '만년필과 수채를 들고 매주 다른 골목에서 스케치합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a18-e1', 'a18', 'studio_visit', '유승아 작업실 산책', '서울 창신동', '예약 확정 후 공개 (예시)', 120, 0, '한 색씩 판을 바꿔 찍으며, 방문객이 직접 한 장 찍어 볼 수 있습니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a19-e1', 'a19', 'studio_visit', '장건우 작업실 산책', '서울 평창동', '예약 확정 후 공개 (예시)', 120, 0, '사다리와 긴 붓을 써서 몇 달에 걸쳐 한 작품을 완성합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a20-e1', 'a20', 'studio_visit', '하예린 작업실 산책', '서울 후암동', '예약 확정 후 공개 (예시)', 120, 0, '노른자와 안료를 섞는 전통 방식 그대로 물감을 만듭니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a21-e1', 'a21', 'studio_visit', '송민호 작업실 산책', '서울 신당동', '예약 확정 후 공개 (예시)', 120, 0, '아크릴과 스프레이를 섞고, 시장 상인들과 함께 주제를 고릅니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a22-e1', 'a22', 'studio_visit', '김라온 작업실 산책', '서울 성수동', '예약 확정 후 공개 (예시)', 120, 0, '작업 과정을 화면에 띄워 보여 주며, 레이어 하나하나를 설명합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a23-e1', 'a23', 'studio_visit', '백시우 작업실 산책', '서울 방배동', '예약 확정 후 공개 (예시)', 120, 0, '직접 키우는 식물 서른여 종을 관찰하며 세밀하게 그립니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a24-e1', 'a24', 'studio_visit', '노하은 작업실 산책', '서울 혜화동', '예약 확정 후 공개 (예시)', 120, 0, '초벌 도자기에 안료로 그리고 가마에서 구워 완성합니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)'),
  ('a25-e1', 'a25', 'studio_visit', '진서준 작업실 산책', '서울 망원동', '예약 확정 후 공개 (예시)', 120, 0, '밤에만 작업하며, 검은 바탕 위에 불빛을 한 점씩 올립니다.', '3일 전까지 전액 환불, 이후 환불 불가 (제안)');

insert into experience_slots (id, experience_id, start_at, capacity, booked, price, member_price, early_open_at, status, duration_min, public_open_at) values
  ('s001', 'a01-e1', '2027-01-13T16:00:00+09:00', 4, 0, 15000, 15000, '2026-12-27T20:00:00+09:00', 'open', 120, '2026-12-30T20:00:00+09:00'),
  ('s002', 'a01-e1', '2027-01-20T11:00:00+09:00', 4, 3, 0, 0, '2027-01-03T20:00:00+09:00', 'open', 90, '2027-01-06T20:00:00+09:00'),
  ('s003', 'a01-e1', '2027-01-27T11:00:00+09:00', 6, 3, 0, 0, '2027-01-10T20:00:00+09:00', 'open', 120, '2027-01-13T20:00:00+09:00'),
  ('s004', 'a02-e1', '2027-01-13T16:00:00+09:00', 4, 1, 0, 0, '2026-12-27T20:00:00+09:00', 'open', 120, '2026-12-30T20:00:00+09:00'),
  ('s005', 'a02-e1', '2027-01-20T16:00:00+09:00', 6, 4, 0, 0, '2027-01-03T20:00:00+09:00', 'open', 60, '2027-01-06T20:00:00+09:00'),
  ('s006', 'a02-e1', '2027-01-27T14:00:00+09:00', 4, 3, 20000, 20000, '2027-01-10T20:00:00+09:00', 'open', 90, '2027-01-13T20:00:00+09:00'),
  ('s007', 'a03-e1', '2027-01-16T16:00:00+09:00', 10, 7, 20000, 20000, '2026-12-30T20:00:00+09:00', 'open', 120, '2027-01-02T20:00:00+09:00'),
  ('s008', 'a03-e1', '2027-01-23T11:00:00+09:00', 4, 3, 15000, 15000, '2027-01-06T20:00:00+09:00', 'open', 120, '2027-01-09T20:00:00+09:00'),
  ('s009', 'a03-e1', '2027-01-30T14:00:00+09:00', 8, 6, 0, 0, '2027-01-13T20:00:00+09:00', 'open', 90, '2027-01-16T20:00:00+09:00'),
  ('s010', 'a04-e1', '2027-01-23T11:00:00+09:00', 4, 2, 30000, 30000, '2027-01-06T20:00:00+09:00', 'open', 120, '2027-01-09T20:00:00+09:00'),
  ('s011', 'a04-e1', '2027-01-30T19:00:00+09:00', 8, 5, 0, 0, '2027-01-13T20:00:00+09:00', 'open', 120, '2027-01-16T20:00:00+09:00'),
  ('s012', 'a04-e1', '2027-02-06T16:00:00+09:00', 10, 9, 0, 0, '2027-01-20T20:00:00+09:00', 'open', 60, '2027-01-23T20:00:00+09:00'),
  ('s013', 'a05-e1', '2027-01-21T16:00:00+09:00', 10, 6, 20000, 20000, '2027-01-04T20:00:00+09:00', 'open', 60, '2027-01-07T20:00:00+09:00'),
  ('s014', 'a05-e1', '2027-01-28T16:00:00+09:00', 10, 6, 15000, 15000, '2027-01-11T20:00:00+09:00', 'open', 120, '2027-01-14T20:00:00+09:00'),
  ('s015', 'a05-e1', '2027-02-04T11:00:00+09:00', 6, 1, 15000, 15000, '2027-01-18T20:00:00+09:00', 'open', 60, '2027-01-21T20:00:00+09:00'),
  ('s016', 'a06-e1', '2027-01-18T16:00:00+09:00', 8, 0, 30000, 30000, '2027-01-01T20:00:00+09:00', 'open', 60, '2027-01-04T20:00:00+09:00'),
  ('s017', 'a06-e1', '2027-01-25T19:00:00+09:00', 10, 6, 0, 0, '2027-01-08T20:00:00+09:00', 'open', 90, '2027-01-11T20:00:00+09:00'),
  ('s018', 'a06-e1', '2027-02-01T19:00:00+09:00', 10, 3, 0, 0, '2027-01-15T20:00:00+09:00', 'open', 60, '2027-01-18T20:00:00+09:00'),
  ('s019', 'a07-e1', '2027-01-28T11:00:00+09:00', 6, 4, 0, 0, '2027-01-11T20:00:00+09:00', 'open', 90, '2027-01-14T20:00:00+09:00'),
  ('s020', 'a07-e1', '2027-02-04T14:00:00+09:00', 4, 3, 15000, 15000, '2027-01-18T20:00:00+09:00', 'open', 120, '2027-01-21T20:00:00+09:00'),
  ('s021', 'a07-e1', '2027-02-11T16:00:00+09:00', 8, 5, 30000, 30000, '2027-01-25T20:00:00+09:00', 'open', 120, '2027-01-28T20:00:00+09:00'),
  ('s022', 'a08-e1', '2027-01-23T11:00:00+09:00', 6, 2, 20000, 20000, '2027-01-06T20:00:00+09:00', 'open', 120, '2027-01-09T20:00:00+09:00'),
  ('s023', 'a08-e1', '2027-01-30T14:00:00+09:00', 10, 0, 15000, 15000, '2027-01-13T20:00:00+09:00', 'open', 120, '2027-01-16T20:00:00+09:00'),
  ('s024', 'a08-e1', '2027-02-06T14:00:00+09:00', 8, 0, 20000, 20000, '2027-01-20T20:00:00+09:00', 'open', 120, '2027-01-23T20:00:00+09:00'),
  ('s025', 'a09-e1', '2027-01-25T14:00:00+09:00', 6, 5, 15000, 15000, '2027-01-08T20:00:00+09:00', 'open', 90, '2027-01-11T20:00:00+09:00'),
  ('s026', 'a09-e1', '2027-02-01T19:00:00+09:00', 6, 5, 0, 0, '2027-01-15T20:00:00+09:00', 'open', 90, '2027-01-18T20:00:00+09:00'),
  ('s027', 'a09-e1', '2027-02-08T16:00:00+09:00', 4, 2, 15000, 15000, '2027-01-22T20:00:00+09:00', 'open', 90, '2027-01-25T20:00:00+09:00'),
  ('s028', 'a10-e1', '2027-01-12T19:00:00+09:00', 6, 4, 0, 0, '2026-12-26T20:00:00+09:00', 'open', 120, '2026-12-29T20:00:00+09:00'),
  ('s029', 'a10-e1', '2027-01-19T16:00:00+09:00', 10, 1, 0, 0, '2027-01-02T20:00:00+09:00', 'open', 120, '2027-01-05T20:00:00+09:00'),
  ('s030', 'a10-e1', '2027-01-26T14:00:00+09:00', 10, 2, 30000, 30000, '2027-01-09T20:00:00+09:00', 'open', 90, '2027-01-12T20:00:00+09:00'),
  ('s031', 'a11-e1', '2027-01-13T19:00:00+09:00', 6, 2, 15000, 15000, '2026-12-27T20:00:00+09:00', 'open', 120, '2026-12-30T20:00:00+09:00'),
  ('s032', 'a11-e1', '2027-01-20T11:00:00+09:00', 6, 5, 0, 0, '2027-01-03T20:00:00+09:00', 'open', 60, '2027-01-06T20:00:00+09:00'),
  ('s033', 'a11-e1', '2027-01-27T19:00:00+09:00', 6, 1, 0, 0, '2027-01-10T20:00:00+09:00', 'open', 60, '2027-01-13T20:00:00+09:00'),
  ('s034', 'a12-e1', '2027-01-22T19:00:00+09:00', 10, 2, 15000, 15000, '2027-01-05T20:00:00+09:00', 'open', 120, '2027-01-08T20:00:00+09:00'),
  ('s035', 'a12-e1', '2027-01-29T19:00:00+09:00', 4, 0, 15000, 15000, '2027-01-12T20:00:00+09:00', 'open', 60, '2027-01-15T20:00:00+09:00'),
  ('s036', 'a12-e1', '2027-02-05T14:00:00+09:00', 6, 4, 0, 0, '2027-01-19T20:00:00+09:00', 'open', 90, '2027-01-22T20:00:00+09:00'),
  ('s037', 'a13-e1', '2027-01-12T19:00:00+09:00', 4, 1, 20000, 20000, '2026-12-26T20:00:00+09:00', 'open', 90, '2026-12-29T20:00:00+09:00'),
  ('s038', 'a13-e1', '2027-01-19T19:00:00+09:00', 10, 3, 20000, 20000, '2027-01-02T20:00:00+09:00', 'open', 120, '2027-01-05T20:00:00+09:00'),
  ('s039', 'a13-e1', '2027-01-26T19:00:00+09:00', 6, 3, 0, 0, '2027-01-09T20:00:00+09:00', 'open', 60, '2027-01-12T20:00:00+09:00'),
  ('s040', 'a14-e1', '2027-01-16T11:00:00+09:00', 8, 5, 15000, 15000, '2026-12-30T20:00:00+09:00', 'open', 60, '2027-01-02T20:00:00+09:00'),
  ('s041', 'a14-e1', '2027-01-23T14:00:00+09:00', 8, 3, 0, 0, '2027-01-06T20:00:00+09:00', 'open', 90, '2027-01-09T20:00:00+09:00'),
  ('s042', 'a14-e1', '2027-01-30T19:00:00+09:00', 10, 3, 15000, 15000, '2027-01-13T20:00:00+09:00', 'open', 60, '2027-01-16T20:00:00+09:00'),
  ('s043', 'a15-e1', '2027-01-11T19:00:00+09:00', 10, 0, 30000, 30000, '2026-12-25T20:00:00+09:00', 'open', 120, '2026-12-28T20:00:00+09:00'),
  ('s044', 'a15-e1', '2027-01-18T16:00:00+09:00', 8, 1, 0, 0, '2027-01-01T20:00:00+09:00', 'open', 120, '2027-01-04T20:00:00+09:00'),
  ('s045', 'a15-e1', '2027-01-25T11:00:00+09:00', 6, 2, 20000, 20000, '2027-01-08T20:00:00+09:00', 'open', 60, '2027-01-11T20:00:00+09:00'),
  ('s046', 'a16-e1', '2027-01-13T19:00:00+09:00', 6, 2, 0, 0, '2026-12-27T20:00:00+09:00', 'open', 120, '2026-12-30T20:00:00+09:00'),
  ('s047', 'a16-e1', '2027-01-20T11:00:00+09:00', 8, 2, 30000, 30000, '2027-01-03T20:00:00+09:00', 'open', 120, '2027-01-06T20:00:00+09:00'),
  ('s048', 'a16-e1', '2027-01-27T16:00:00+09:00', 4, 0, 20000, 20000, '2027-01-10T20:00:00+09:00', 'open', 60, '2027-01-13T20:00:00+09:00'),
  ('s049', 'a17-e1', '2027-01-09T11:00:00+09:00', 6, 5, 15000, 15000, '2026-12-23T20:00:00+09:00', 'open', 120, '2026-12-26T20:00:00+09:00'),
  ('s050', 'a17-e1', '2027-01-16T14:00:00+09:00', 4, 0, 15000, 15000, '2026-12-30T20:00:00+09:00', 'open', 90, '2027-01-02T20:00:00+09:00'),
  ('s051', 'a17-e1', '2027-01-23T16:00:00+09:00', 6, 2, 15000, 15000, '2027-01-06T20:00:00+09:00', 'open', 120, '2027-01-09T20:00:00+09:00'),
  ('s052', 'a18-e1', '2027-01-10T19:00:00+09:00', 6, 3, 0, 0, '2026-12-24T20:00:00+09:00', 'open', 60, '2026-12-27T20:00:00+09:00'),
  ('s053', 'a18-e1', '2027-01-17T19:00:00+09:00', 10, 6, 20000, 20000, '2026-12-31T20:00:00+09:00', 'open', 120, '2027-01-03T20:00:00+09:00'),
  ('s054', 'a18-e1', '2027-01-24T14:00:00+09:00', 6, 1, 15000, 15000, '2027-01-07T20:00:00+09:00', 'open', 90, '2027-01-10T20:00:00+09:00'),
  ('s055', 'a19-e1', '2027-01-11T19:00:00+09:00', 4, 2, 15000, 15000, '2026-12-25T20:00:00+09:00', 'open', 120, '2026-12-28T20:00:00+09:00'),
  ('s056', 'a19-e1', '2027-01-18T11:00:00+09:00', 8, 2, 15000, 15000, '2027-01-01T20:00:00+09:00', 'open', 90, '2027-01-04T20:00:00+09:00'),
  ('s057', 'a19-e1', '2027-01-25T19:00:00+09:00', 8, 4, 20000, 20000, '2027-01-08T20:00:00+09:00', 'open', 60, '2027-01-11T20:00:00+09:00'),
  ('s058', 'a20-e1', '2027-01-15T11:00:00+09:00', 10, 4, 15000, 15000, '2026-12-29T20:00:00+09:00', 'open', 90, '2027-01-01T20:00:00+09:00'),
  ('s059', 'a20-e1', '2027-01-22T11:00:00+09:00', 6, 2, 0, 0, '2027-01-05T20:00:00+09:00', 'open', 60, '2027-01-08T20:00:00+09:00'),
  ('s060', 'a20-e1', '2027-01-29T19:00:00+09:00', 6, 0, 30000, 30000, '2027-01-12T20:00:00+09:00', 'open', 120, '2027-01-15T20:00:00+09:00'),
  ('s061', 'a21-e1', '2027-01-27T16:00:00+09:00', 10, 7, 15000, 15000, '2027-01-10T20:00:00+09:00', 'open', 120, '2027-01-13T20:00:00+09:00'),
  ('s062', 'a21-e1', '2027-02-03T14:00:00+09:00', 8, 6, 15000, 15000, '2027-01-17T20:00:00+09:00', 'open', 60, '2027-01-20T20:00:00+09:00'),
  ('s063', 'a21-e1', '2027-02-10T14:00:00+09:00', 4, 0, 0, 0, '2027-01-24T20:00:00+09:00', 'open', 60, '2027-01-27T20:00:00+09:00'),
  ('s064', 'a22-e1', '2027-01-10T19:00:00+09:00', 6, 0, 30000, 30000, '2026-12-24T20:00:00+09:00', 'open', 90, '2026-12-27T20:00:00+09:00'),
  ('s065', 'a22-e1', '2027-01-17T11:00:00+09:00', 4, 0, 30000, 30000, '2026-12-31T20:00:00+09:00', 'open', 120, '2027-01-03T20:00:00+09:00'),
  ('s066', 'a22-e1', '2027-01-24T11:00:00+09:00', 8, 3, 15000, 15000, '2027-01-07T20:00:00+09:00', 'open', 90, '2027-01-10T20:00:00+09:00'),
  ('s067', 'a23-e1', '2027-01-18T11:00:00+09:00', 6, 1, 20000, 20000, '2027-01-01T20:00:00+09:00', 'open', 120, '2027-01-04T20:00:00+09:00'),
  ('s068', 'a23-e1', '2027-01-25T16:00:00+09:00', 8, 2, 0, 0, '2027-01-08T20:00:00+09:00', 'open', 120, '2027-01-11T20:00:00+09:00'),
  ('s069', 'a23-e1', '2027-02-01T11:00:00+09:00', 10, 4, 0, 0, '2027-01-15T20:00:00+09:00', 'open', 90, '2027-01-18T20:00:00+09:00'),
  ('s070', 'a24-e1', '2027-01-12T11:00:00+09:00', 10, 7, 0, 0, '2026-12-26T20:00:00+09:00', 'open', 90, '2026-12-29T20:00:00+09:00'),
  ('s071', 'a24-e1', '2027-01-19T16:00:00+09:00', 10, 3, 15000, 15000, '2027-01-02T20:00:00+09:00', 'open', 90, '2027-01-05T20:00:00+09:00'),
  ('s072', 'a24-e1', '2027-01-26T11:00:00+09:00', 4, 2, 20000, 20000, '2027-01-09T20:00:00+09:00', 'open', 60, '2027-01-12T20:00:00+09:00'),
  ('s073', 'a25-e1', '2027-01-24T19:00:00+09:00', 10, 4, 15000, 15000, '2027-01-07T20:00:00+09:00', 'open', 90, '2027-01-10T20:00:00+09:00'),
  ('s074', 'a25-e1', '2027-01-31T16:00:00+09:00', 10, 5, 0, 0, '2027-01-14T20:00:00+09:00', 'open', 90, '2027-01-17T20:00:00+09:00'),
  ('s075', 'a25-e1', '2027-02-07T11:00:00+09:00', 8, 5, 30000, 30000, '2027-01-21T20:00:00+09:00', 'open', 90, '2027-01-24T20:00:00+09:00');

insert into visit_passes (id, subscription_id, user_id, room_id, quarter, used_booking_id, expires_at) values
  ('vp001', 'sub001', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'a04', '2027-Q1', null, '2027-03-31T23:59:59+09:00'),
  ('vp002', 'sub002', 'd072161a-caeb-172b-9738-14bcb0aacaed', 'a02', '2027-Q1', null, '2027-03-31T23:59:59+09:00'),
  ('vp003', 'sub003', 'a71589ad-b213-d6e0-92ec-6f2534870398', 'a01', '2027-Q1', null, '2027-03-31T23:59:59+09:00');

insert into bookings (id, slot_id, user_id, headcount, amount, phone, status, qr_code, created_at, visit_pass_id) values
  ('b001', 's010', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 1, 0, '010-0000-0000 (예시)', 'confirmed', 'DEMO-B001', '2026-12-10T21:00:00+09:00', 'vp001');

insert into products (id, room_id, kind, title, price, stock, min_tier_level, sale_start_at, image_url, status) values
  ('pr001', 'a01', 'drop', '성수동 저녁빛 드로잉 (한정 10점)', 180000, 10, 1, '2027-01-15T20:00:00+09:00', '../assets/images/art/drop1.svg', 'scheduled'),
  ('pr002', 'a02', 'item', '서촌 골목 엽서 세트', 15000, 50, 0, '2026-12-10T10:00:00+09:00', '../assets/images/art/card2.svg', 'on_sale'),
  ('pr003', 'a03', 'drop', '연남동 소품 판화 (한정 20점)', 90000, 20, 1, '2027-01-20T20:00:00+09:00', '../assets/images/art/drop3.svg', 'scheduled');

insert into payments (id, user_id, target_type, target_id, amount, provider, status, paid_at) values
  ('pay001', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'subscription', 'sub001', 19000, 'portone_toss', 'paid', '2026-12-10T10:00:00+09:00'),
  ('pay002', 'd072161a-caeb-172b-9738-14bcb0aacaed', 'subscription', 'sub002', 190000, 'kakaopay', 'paid', '2026-12-03T10:00:00+09:00'),
  ('pay003', 'a71589ad-b213-d6e0-92ec-6f2534870398', 'subscription', 'sub003', 19000, 'tosspay', 'paid', '2026-12-04T10:00:00+09:00');

insert into notifications (id, user_id, kind, title, link, read, created_at) values
  ('n001', 'fd2e91d0-593a-c8b1-071a-73f781d5ad8a', 'slot_open', '이하람 작업실 2월 회차가 콜렉터에게 먼저 열렸어요', '/rooms/a04/experiences', false, '2026-12-11T09:00:00+09:00');

update visit_passes set used_booking_id = 'b001' where id = 'vp001';

commit;
