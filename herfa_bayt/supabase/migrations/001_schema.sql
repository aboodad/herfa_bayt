-- =====================================================================
-- حِرفة وبيت | 001 — هيكل قاعدة البيانات (الأنواع والجداول)
-- يُنشئ كل الأنواع (enums) والجداول والعلاقات والفهارس.
-- =====================================================================

-- ---------- الأنواع (Enums) ----------
create type public.user_role         as enum ('customer', 'family', 'admin');
create type public.account_status    as enum ('active', 'suspended');
create type public.family_status     as enum ('pending', 'approved', 'rejected', 'suspended');
create type public.moderation_status as enum ('pending_review', 'approved', 'rejected');
create type public.order_status      as enum ('new', 'preparing', 'ready', 'completed', 'rejected', 'cancelled');
create type public.payment_status    as enum ('unpaid', 'paid');
create type public.payment_method    as enum ('cash', 'transfer', 'wallet');
create type public.delivery_type     as enum ('delivery', 'pickup');
create type public.ad_type           as enum ('product', 'family', 'category', 'offers', 'url');
create type public.discount_type     as enum ('percent', 'fixed');
create type public.conversation_type as enum ('customer_family', 'family_admin');
create type public.conversation_status as enum ('open', 'in_progress', 'closed');
create type public.message_type      as enum ('text', 'image', 'audio', 'product');
create type public.report_status     as enum ('open', 'resolved', 'dismissed');
create type public.report_target     as enum ('product', 'family', 'order', 'user', 'review', 'conversation');
create type public.broadcast_audience as enum ('all_users', 'all_customers', 'all_families');

-- ---------- المدن ----------
create table public.cities (
  id          serial primary key,
  name        text not null unique,
  is_active   boolean not null default true,
  sort_order  int not null default 0
);

-- ---------- الملفات الشخصية (مرتبطة بحساب المصادقة) ----------
create table public.profiles (
  id                 uuid primary key references auth.users (id) on delete cascade,
  role               public.user_role not null default 'customer',
  full_name          text,
  phone              text,
  avatar_url         text,
  city_id            int references public.cities (id),
  language           text not null default 'ar',
  is_anonymous       boolean not null default false,
  status             public.account_status not null default 'active',
  notification_prefs jsonb not null default '{"orders": true, "offers": true, "chat": true}',
  created_at         timestamptz not null default now()
);

-- ---------- أجهزة المستخدمين (توكنات FCM) ----------
create table public.user_devices (
  id          bigserial primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  fcm_token   text not null unique,
  platform    text not null default 'android',
  updated_at  timestamptz not null default now()
);

-- ---------- متاجر الأسر المنتجة ----------
create table public.families (
  id                uuid primary key default gen_random_uuid(),
  owner_id          uuid not null unique references public.profiles (id) on delete cascade,
  store_name        text not null,
  bio               text,
  story             text,
  avatar_url        text,
  cover_url         text,
  whatsapp_number   text not null,
  city_id           int references public.cities (id),
  status            public.family_status not null default 'pending',
  rejection_reason  text,
  is_open           boolean not null default true,
  working_hours     jsonb not null default '{"from": "09:00", "to": "21:00", "days_off": []}',
  delivery_fee      numeric(10,2) not null default 0,
  offers_pickup     boolean not null default true,
  offers_delivery   boolean not null default true,
  rating_avg        numeric(3,2) not null default 0,
  rating_count      int not null default 0,
  orders_count      int not null default 0,
  created_at        timestamptz not null default now()
);

-- ---------- التصنيفات الديناميكية ----------
create table public.categories (
  id                  serial primary key,
  name                text not null unique,
  icon                text not null default 'category',
  color_hex           text not null default '#C85028',
  sort_order          int not null default 0,
  is_active           boolean not null default true,
  requires_prep_time  boolean not null default false
);

-- ---------- المنتجات ----------
create table public.products (
  id                 uuid primary key default gen_random_uuid(),
  family_id          uuid not null references public.families (id) on delete cascade,
  category_id        int not null references public.categories (id),
  name               text not null,
  description        text,
  price              numeric(10,2) not null check (price >= 0),
  prep_time_text     text,
  stock_qty          int check (stock_qty is null or stock_qty >= 0),
  is_available       boolean not null default true,
  moderation_status  public.moderation_status not null default 'pending_review',
  rejection_reason   text,
  pending_changes    jsonb,
  rating_avg         numeric(3,2) not null default 0,
  rating_count       int not null default 0,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index products_family_idx   on public.products (family_id);
create index products_category_idx on public.products (category_id);
create index products_status_idx   on public.products (moderation_status);

create table public.product_images (
  id          bigserial primary key,
  product_id  uuid not null references public.products (id) on delete cascade,
  url         text not null,
  sort_order  int not null default 0
);

create table public.product_variants (
  id          bigserial primary key,
  product_id  uuid not null references public.products (id) on delete cascade,
  name        text not null,
  price       numeric(10,2) not null check (price >= 0),
  sort_order  int not null default 0
);

-- ---------- المفضلة والمتابعة والعناوين ----------
create table public.favorites (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  product_id  uuid not null references public.products (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, product_id)
);

create table public.family_follows (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  family_id   uuid not null references public.families (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, family_id)
);

create table public.addresses (
  id          bigserial primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  label       text not null default 'المنزل',
  city_id     int references public.cities (id),
  details     text not null,
  is_default  boolean not null default false,
  created_at  timestamptz not null default now()
);

-- ---------- العروض والكوبونات ----------
create table public.offers (
  id              uuid primary key default gen_random_uuid(),
  product_id      uuid not null references public.products (id) on delete cascade,
  family_id       uuid not null references public.families (id) on delete cascade,
  discount_type   public.discount_type not null default 'percent',
  discount_value  numeric(10,2) not null check (discount_value > 0),
  start_at        timestamptz not null default now(),
  end_at          timestamptz not null,
  max_qty         int,
  sold_qty        int not null default 0,
  is_active       boolean not null default true,
  created_at      timestamptz not null default now(),
  check (end_at > start_at)
);

create table public.coupons (
  id              uuid primary key default gen_random_uuid(),
  code            text not null unique,
  family_id       uuid references public.families (id) on delete cascade, -- فارغ = كوبون عام من الإدارة
  discount_type   public.discount_type not null default 'percent',
  value           numeric(10,2) not null check (value > 0),
  min_order       numeric(10,2) not null default 0,
  usage_limit     int,
  used_count      int not null default 0,
  expires_at      timestamptz,
  is_active       boolean not null default true,
  created_at      timestamptz not null default now()
);

-- ---------- الطلبات ----------
create sequence public.order_code_seq start 1001;

create table public.orders (
  id                  uuid primary key default gen_random_uuid(),
  order_code          text not null unique default (
                        'HB-' || to_char(now() at time zone 'Asia/Aden', 'YYMMDD') || '-' ||
                        lpad(nextval('public.order_code_seq')::text, 4, '0')),
  customer_id         uuid references public.profiles (id) on delete set null,
  family_id           uuid references public.families (id) on delete set null,
  status              public.order_status not null default 'new',
  payment_method      public.payment_method not null default 'cash',
  payment_status      public.payment_status not null default 'unpaid',
  delivery_type       public.delivery_type not null default 'delivery',
  delivery_fee        numeric(10,2) not null default 0,
  customer_name       text not null,
  customer_phone      text not null,
  address_text        text,
  notes               text,
  scheduled_at        timestamptz,
  coupon_code         text,
  subtotal            numeric(10,2) not null default 0,
  discount_amount     numeric(10,2) not null default 0,
  total_amount        numeric(10,2) not null default 0,
  cancel_reason       text,
  cancelled_by        uuid,
  whatsapp_opened_at  timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
create index orders_customer_idx on public.orders (customer_id, created_at desc);
create index orders_family_idx   on public.orders (family_id, created_at desc);

create table public.order_items (
  id            bigserial primary key,
  order_id      uuid not null references public.orders (id) on delete cascade,
  product_id    uuid references public.products (id) on delete set null,
  variant_id    bigint references public.product_variants (id) on delete set null,
  product_name  text not null,
  variant_name  text,
  unit_price    numeric(10,2) not null,
  quantity      int not null check (quantity > 0),
  notes         text,
  line_total    numeric(10,2) not null
);

create table public.order_status_history (
  id          bigserial primary key,
  order_id    uuid not null references public.orders (id) on delete cascade,
  status      public.order_status not null,
  changed_by  uuid,
  note        text,
  created_at  timestamptz not null default now()
);

-- ---------- التقييمات ----------
create table public.reviews (
  id            uuid primary key default gen_random_uuid(),
  order_id      uuid not null references public.orders (id) on delete cascade,
  product_id    uuid not null references public.products (id) on delete cascade,
  family_id     uuid not null references public.families (id) on delete cascade,
  customer_id   uuid references public.profiles (id) on delete set null,
  customer_name text,
  rating        int not null check (rating between 1 and 5),
  comment       text,
  image_url     text,
  family_reply  text,
  is_visible    boolean not null default true,
  created_at    timestamptz not null default now(),
  unique (order_id, product_id)
);

-- ---------- الإعلانات (بطاقات الصفحة الرئيسية) ----------
create table public.ads (
  id                uuid primary key default gen_random_uuid(),
  title             text not null,
  subtitle          text,
  badge_text        text,
  image_url         text,
  ad_type           public.ad_type not null default 'offers',
  target_id         text,                 -- معرف المنتج أو الأسرة أو التصنيف
  url               text,                 -- للروابط الخارجية (أدمن فقط)
  owner_family_id   uuid references public.families (id) on delete cascade,
  city_id           int references public.cities (id),
  start_at          timestamptz not null default now(),
  end_at            timestamptz not null default (now() + interval '7 days'),
  show_countdown    boolean not null default false,
  sort_order        int not null default 0,
  status            public.moderation_status not null default 'pending_review',
  rejection_reason  text,
  views_count       int not null default 0,
  clicks_count      int not null default 0,
  created_by        uuid references public.profiles (id) on delete set null,
  created_at        timestamptz not null default now()
);

create table public.ad_events (
  id          bigserial primary key,
  ad_id       uuid not null references public.ads (id) on delete cascade,
  user_id     uuid,
  event       text not null check (event in ('view', 'click')),
  created_at  timestamptz not null default now()
);

-- ---------- الإشعارات ----------
create table public.notifications (
  id          bigserial primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  title       text not null,
  body        text not null,
  type        text not null default 'system',   -- order | product | family | chat | ad | system
  data        jsonb not null default '{}',
  is_read     boolean not null default false,
  created_at  timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.broadcasts (
  id          bigserial primary key,
  title       text not null,
  body        text not null,
  audience    public.broadcast_audience not null default 'all_users',
  created_by  uuid references public.profiles (id) on delete set null,
  created_at  timestamptz not null default now()
);

-- ---------- المحادثات ----------
create table public.conversations (
  id                  uuid primary key default gen_random_uuid(),
  type                public.conversation_type not null,
  customer_id         uuid references public.profiles (id) on delete cascade,
  family_id           uuid not null references public.families (id) on delete cascade,
  order_id            uuid references public.orders (id) on delete set null,
  product_id          uuid references public.products (id) on delete set null,
  subject             text,
  status              public.conversation_status not null default 'open',
  assigned_admin_id   uuid references public.profiles (id) on delete set null,
  blocked_by          uuid,
  last_message        text,
  last_message_at     timestamptz,
  last_sender_id      uuid,
  customer_last_read  timestamptz,
  family_last_read    timestamptz,
  admin_last_read     timestamptz,
  created_at          timestamptz not null default now()
);
create index conversations_family_idx   on public.conversations (family_id, last_message_at desc);
create index conversations_customer_idx on public.conversations (customer_id, last_message_at desc);

create table public.messages (
  id               bigserial primary key,
  conversation_id  uuid not null references public.conversations (id) on delete cascade,
  sender_id        uuid not null references public.profiles (id) on delete cascade,
  type             public.message_type not null default 'text',
  body             text,
  attachment_url   text,       -- مسار داخل مجلد chat-media
  product_id       uuid references public.products (id) on delete set null,
  created_at       timestamptz not null default now()
);
create index messages_conversation_idx on public.messages (conversation_id, created_at);

-- ---------- البلاغات ----------
create table public.reports (
  id           uuid primary key default gen_random_uuid(),
  reporter_id  uuid references public.profiles (id) on delete set null,
  target_type  public.report_target not null,
  target_id    uuid not null,
  reason       text not null,
  details      text,
  status       public.report_status not null default 'open',
  admin_note   text,
  resolved_by  uuid references public.profiles (id) on delete set null,
  created_at   timestamptz not null default now()
);

-- ---------- إعدادات التطبيق والصفحات وسجل التدقيق ----------
create table public.app_settings (
  key         text primary key,
  value       jsonb not null,
  updated_by  uuid references public.profiles (id) on delete set null,
  updated_at  timestamptz not null default now()
);

create table public.app_pages (
  slug        text primary key,
  title       text not null,
  content     text not null,
  updated_at  timestamptz not null default now()
);

create table public.audit_logs (
  id          bigserial primary key,
  actor_id    uuid,
  action      text not null,
  entity      text not null,
  entity_id   text,
  details     jsonb not null default '{}',
  created_at  timestamptz not null default now()
);

-- ---------- مخطط خاص غير مكشوف عبر الـ API ----------
create schema if not exists private;
create table private.config (
  key    text primary key,
  value  text not null
);
revoke all on schema private from public, anon, authenticated;
