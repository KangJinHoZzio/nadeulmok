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
