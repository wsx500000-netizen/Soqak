create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  full_name text not null default '',
  avatar_url text not null default '',
  is_verified boolean not null default false,
  role text not null default 'buyer'
    check (role in ('buyer', 'supervisor', 'admin')),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.listings (
  id text primary key,
  title text not null,
  category text not null,
  location text not null,
  country_code text not null default 'YE'
    check (country_code in ('YE', 'SA')),
  city text not null default '',
  district text not null default '',
  subcategory text not null default '',
  price bigint not null check (price >= 0),
  currency text not null default 'YER'
    check (currency in ('YER', 'SAR', 'USD')),
  condition text not null default 'used'
    check (condition in ('new', 'used')),
  phone_number text not null default '',
  whatsapp_number text not null default '',
  image_url text not null default '',
  image_urls text[] not null default '{}',
  description text not null default '',
  is_featured boolean not null default false,
  created_by uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'sold')),
  created_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists full_name text not null default '';
alter table public.profiles
  add column if not exists avatar_url text not null default '';
alter table public.profiles
  add column if not exists is_verified boolean not null default false;
alter table public.listings
  add column if not exists image_urls text[] not null default '{}';
alter table public.listings
  add column if not exists country_code text not null default 'YE'
    check (country_code in ('YE', 'SA'));
alter table public.listings
  add column if not exists city text not null default '';
alter table public.listings
  add column if not exists district text not null default '';
alter table public.listings
  add column if not exists subcategory text not null default '';
alter table public.listings
  add column if not exists currency text not null default 'YER'
    check (currency in ('YER', 'SAR', 'USD'));
alter table public.listings
  add column if not exists condition text not null default 'used'
    check (condition in ('new', 'used'));
alter table public.listings
  add column if not exists phone_number text not null default '';
alter table public.listings
  add column if not exists whatsapp_number text not null default '';
update public.listings
set city = location
where city = '';
update public.listings
set country_code = 'SA',
    currency = 'SAR'
where country_code = 'YE'
  and city in (
    'الرياض', 'جدة', 'مكة', 'مكة المكرمة', 'المدينة', 'المدينة المنورة',
    'الدمام', 'الخبر',
    'الطائف', 'أبها', 'تبوك', 'بريدة', 'القصيم', 'حائل', 'جازان', 'نجران',
    'ينبع', 'الأحساء', 'الجبيل', 'عرعر', 'سكاكا', 'الباحة'
  );
update public.listings set city = 'مكة المكرمة' where city = 'مكة';
update public.listings set city = 'المدينة المنورة' where city = 'المدينة';
update public.listings
set currency = case when country_code = 'SA' then 'SAR' else 'YER' end
where currency not in ('YER', 'SAR', 'USD');
alter table public.listings
  drop constraint if exists listings_currency_check;
alter table public.listings
  add constraint listings_currency_check
  check (currency in ('YER', 'SAR', 'USD'));
alter table public.listings
  drop constraint if exists listings_country_currency_check;
alter table public.listings
  drop constraint if exists listings_status_check;
alter table public.listings
  add constraint listings_status_check
  check (status in ('pending', 'approved', 'rejected', 'sold'));

-- Legacy commerce tables are retained for existing installations only.
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  title text not null,
  total bigint not null check (total >= 0),
  status text not null default 'قيد المراجعة',
  created_at timestamptz not null default now()
);

create table if not exists public.favorites (
  user_id uuid not null references public.profiles (id) on delete cascade,
  listing_id text not null references public.listings (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, listing_id)
);

create table if not exists public.cart_items (
  user_id uuid not null references public.profiles (id) on delete cascade,
  listing_id text not null references public.listings (id) on delete cascade,
  quantity integer not null check (quantity > 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, listing_id)
);

create table if not exists public.addresses (
  id text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  label text not null,
  recipient text not null,
  phone text not null,
  details text not null,
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id text not null references public.listings (id) on delete cascade,
  buyer_id uuid not null references public.profiles (id) on delete cascade,
  seller_id uuid not null references public.profiles (id) on delete cascade,
  is_favorite boolean not null default false,
  unread_count integer not null default 0 check (unread_count >= 0),
  last_message text not null default '',
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (listing_id, buyer_id),
  check (buyer_id <> seller_id)
);
alter table public.conversations
  add column if not exists is_favorite boolean not null default false;
alter table public.conversations
  add column if not exists unread_count integer not null default 0;
alter table public.conversations
  add column if not exists last_message text not null default '';
alter table public.conversations
  add column if not exists updated_at timestamptz not null default now();

create table if not exists public.conversation_settings (
  conversation_id uuid not null references public.conversations (id)
    on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  is_favorite boolean not null default false,
  unread_count integer not null default 0 check (unread_count >= 0),
  last_read_at timestamptz not null default now(),
  hidden_at timestamptz,
  primary key (conversation_id, user_id)
);

create table if not exists public.blocked_users (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create table if not exists public.system_announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  is_active boolean not null default true,
  published_at timestamptz not null default now()
);

create table if not exists public.user_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  notification_type text not null
    check (notification_type in ('new_message', 'phone_reveal', 'listing_update')),
  title text not null,
  body text not null,
  conversation_id uuid references public.conversations (id) on delete cascade,
  listing_id text references public.listings (id) on delete cascade,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.user_preferences (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  chat_notifications boolean not null default true,
  phone_reveal_notifications boolean not null default true,
  listing_updates boolean not null default true,
  show_online_status boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.exchange_rates (
  code text primary key
    check (code in ('SAR_TO_YER', 'USD_TO_YER')),
  yer_per_unit numeric(14,4) not null check (yer_per_unit > 0),
  updated_at timestamptz not null default now()
);
insert into public.exchange_rates (code, yer_per_unit)
values ('SAR_TO_YER', 640), ('USD_TO_YER', 2400)
on conflict (code) do nothing;

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id)
    on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  body text not null default '',
  message_type text not null default 'user'
    check (message_type in ('text','user','image','audio','file','system')),
  image_path text,
  media_path text,
  media_name text not null default '',
  media_size bigint not null default 0 check (media_size >= 0),
  duration_seconds integer not null default 0 check (duration_seconds >= 0),
  created_at timestamptz not null default now()
);
alter table public.messages
  alter column body set default '';
alter table public.messages
  drop constraint if exists messages_body_check;
alter table public.messages
  add column if not exists message_type text not null default 'user';
alter table public.messages
  add column if not exists image_path text;
alter table public.messages
  add column if not exists media_path text;
alter table public.messages
  add column if not exists media_name text not null default '';
alter table public.messages
  add column if not exists media_size bigint not null default 0;
alter table public.messages
  add column if not exists duration_seconds integer not null default 0;
update public.messages
set message_type = 'text'
where message_type = 'user';
alter table public.messages
  drop constraint if exists messages_message_type_check;
alter table public.messages
  add constraint messages_message_type_check
  check (message_type in ('text', 'image', 'audio', 'file', 'system'));
alter table public.messages
  drop constraint if exists messages_body_check;
alter table public.messages
  add constraint messages_body_check
  check (
    (
      message_type in ('image', 'audio', 'file')
      and media_path is not null
    )
    or (
      message_type in ('text', 'system')
      and char_length(btrim(body)) between 1 and 2000
    )
  );

create table if not exists public.seller_phone_reveals (
  listing_id text not null references public.listings (id) on delete cascade,
  buyer_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (listing_id, buyer_id)
);

create table if not exists public.support_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  listing_id text not null references public.listings (id) on delete cascade,
  conversation_id uuid references public.conversations (id) on delete set null,
  reporter_id uuid not null references public.profiles (id) on delete cascade,
  reason text not null check (char_length(btrim(reason)) between 2 and 120),
  details text not null default '',
  status text not null default 'open'
    check (status in ('open', 'reviewed', 'dismissed')),
  created_at timestamptz not null default now()
);
alter table public.reports
  add column if not exists conversation_id uuid
    references public.conversations (id) on delete set null;

create table if not exists public.seller_reviews (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles (id) on delete cascade,
  reviewer_id uuid not null references public.profiles (id) on delete cascade,
  listing_id text not null references public.listings (id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  comment text not null default '',
  created_at timestamptz not null default now(),
  unique (seller_id, reviewer_id, listing_id)
);

create index if not exists listings_status_featured_created_idx
  on public.listings (status, is_featured desc, created_at desc);
create index if not exists listings_created_by_created_idx
  on public.listings (created_by, created_at desc);
create index if not exists orders_user_created_idx
  on public.orders (user_id, created_at desc);
create index if not exists conversations_participants_created_idx
  on public.conversations (buyer_id, seller_id, created_at desc);
create index if not exists messages_conversation_created_idx
  on public.messages (conversation_id, created_at);
create index if not exists user_notifications_user_created_idx
  on public.user_notifications (user_id, created_at desc);
create index if not exists conversation_settings_inbox_idx
  on public.conversation_settings (user_id, hidden_at, is_favorite);
create index if not exists support_messages_user_created_idx
  on public.support_messages (user_id, created_at);
create index if not exists reports_status_created_idx
  on public.reports (status, created_at desc);
create index if not exists listings_country_city_district_status_idx
  on public.listings (country_code, city, district, status);
create index if not exists seller_reviews_seller_created_idx
  on public.seller_reviews (seller_id, created_at desc);

drop function if exists public.search_listings(
  text, text, text, text, bigint, bigint, text
);
drop function if exists public.search_listings(
  text, text, text, text, bigint, bigint, text, text, text
);
create or replace function public.search_listings(
  search_text text default null,
  target_country_code text default null,
  target_city text default null,
  target_category text default null,
  min_price bigint default null,
  max_price bigint default null,
  target_condition text default null,
  target_district text default null,
  target_currency text default null,
  target_subcategory text default null
)
returns setof public.listings
language sql
stable
set search_path = ''
as $$
  select l.*
  from public.listings l
  where l.status = 'approved'
    and (
      nullif(btrim(search_text), '') is null
      or l.title ilike '%' || btrim(search_text) || '%'
      or l.description ilike '%' || btrim(search_text) || '%'
    )
    and (target_country_code is null or l.country_code = target_country_code)
    and (target_city is null or l.city = target_city)
    and (target_district is null or l.district = target_district)
    and (target_currency is null or l.currency = target_currency)
    and (
      target_category is null
      or l.category = target_category
      or l.subcategory = target_category
      or (
        target_category = 'سيارات ومركبات'
        and l.category in ('السيارات', 'سيارات')
      )
      or (
        target_category in ('عقارات للبيع', 'عقارات للإيجار')
        and l.category = 'العقارات'
      )
      or (target_category = 'موبايل وتابلت' and l.category = 'هواتف')
      or (
        target_category = 'لابتوب وكمبيوتر'
        and l.category = 'أجهزة كمبيوتر'
      )
      or (
        target_category = 'إلكترونيات وشاشات'
        and l.category in ('الإلكترونيات', 'الكترونيات')
      )
      or (
        target_category = 'منزل وحديقة'
        and l.category in ('الأثاث والديكور', 'اثاث')
      )
      or (
        target_category = 'موضة وأطفال'
        and l.category = 'الموضة والجمال'
      )
      or (
        target_category = 'وظائف وخدمات'
        and l.category in ('الوظائف', 'الخدمات')
      )
      or (
        target_category in ('الإلكترونيات', 'الكترونيات')
        and l.category in ('هواتف', 'أجهزة كمبيوتر', 'الإلكترونيات', 'الكترونيات')
      )
      or (
        target_category in ('الأثاث والديكور', 'اثاث', 'أثاث')
        and l.category in ('الأثاث والديكور', 'اثاث', 'أثاث')
      )
    )
    and (target_subcategory is null or l.subcategory = target_subcategory)
    and (min_price is null or l.price >= min_price)
    and (max_price is null or l.price <= max_price)
    and (target_condition is null or l.condition = target_condition)
  order by l.is_featured desc, l.created_at desc
  limit 250;
$$;

create or replace function public.get_public_seller_profile(
  target_seller_id uuid
)
returns table (
  full_name text,
  avatar_url text,
  is_verified boolean,
  average_rating numeric,
  review_count bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    coalesce(nullif(p.full_name, ''), 'بائع سوقك'),
    p.avatar_url,
    p.is_verified,
    coalesce(avg(r.rating), 0)::numeric,
    count(r.id)
  from public.profiles p
  left join public.seller_reviews r on r.seller_id = p.id
  where p.id = target_seller_id and p.is_active
  group by p.id, p.full_name, p.avatar_url, p.is_verified;
$$;

create or replace function public.mark_listing_sold(
  target_listing_id text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;

  update public.listings
  set status = 'sold'
  where id = target_listing_id
    and created_by = current_user_id
    and status = 'approved';

  if not found then
    raise exception 'Approved listing not found for current seller';
  end if;
end;
$$;

create or replace function public.create_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name, avatar_url)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    coalesce(new.raw_user_meta_data ->> 'avatar_url', '')
  );
  return new;
end;
$$;

drop trigger if exists create_profile_after_signup on auth.users;
create trigger create_profile_after_signup
  after insert on auth.users
  for each row execute function public.create_profile_for_new_user();

create or replace function public.has_staff_role()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles
    where id = (select auth.uid())
      and is_active
      and role in ('admin', 'supervisor')
  );
$$;

create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles
    where id = (select auth.uid())
      and is_active
  );
$$;

alter table public.profiles enable row level security;
alter table public.listings enable row level security;
alter table public.orders enable row level security;
alter table public.favorites enable row level security;
alter table public.cart_items enable row level security;
alter table public.addresses enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_settings enable row level security;
alter table public.blocked_users enable row level security;
alter table public.system_announcements enable row level security;
alter table public.user_notifications enable row level security;
alter table public.user_preferences enable row level security;
alter table public.exchange_rates enable row level security;
alter table public.messages enable row level security;
alter table public.seller_phone_reveals enable row level security;
alter table public.support_messages enable row level security;
alter table public.reports enable row level security;
alter table public.seller_reviews enable row level security;

grant select on public.profiles to authenticated;
grant update (full_name, avatar_url) on public.profiles to authenticated;
grant select on public.listings to anon, authenticated;
grant insert, update, delete on public.listings to authenticated;
grant select, insert on public.orders to authenticated;
grant select, insert, delete on public.favorites to authenticated;
grant select, insert, update, delete on public.cart_items to authenticated;
grant select, insert, update, delete on public.addresses to authenticated;
grant select on public.conversations to authenticated;
grant select, insert on public.messages to authenticated;
grant select on public.conversation_settings to authenticated;
grant select on public.blocked_users to authenticated;
grant select on public.system_announcements to anon, authenticated;
grant insert, update, delete on public.system_announcements to authenticated;
grant select on public.user_notifications to authenticated;
grant update (read_at) on public.user_notifications to authenticated;
grant select, insert, update on public.user_preferences to authenticated;
grant select on public.exchange_rates to anon, authenticated;
revoke all on public.seller_phone_reveals from public, anon, authenticated;
grant select, insert on public.support_messages to authenticated;
grant select, insert on public.reports to authenticated;
grant select on public.seller_reviews to anon, authenticated;
grant insert on public.seller_reviews to authenticated;

drop policy if exists "Users read own profile and staff read all" on public.profiles;
create policy "Users read own profile and staff read all"
  on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.has_staff_role()));

drop policy if exists "Users update own public profile" on public.profiles;
create policy "Users update own public profile"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()) and (select public.is_active_user()))
  with check (id = (select auth.uid()) and (select public.is_active_user()));

drop policy if exists "Staff update profiles" on public.profiles;
create policy "Staff update profiles"
  on public.profiles for update to authenticated
  using ((select public.has_staff_role()))
  with check ((select public.has_staff_role()));

drop policy if exists "Approved listings are public" on public.listings;
create policy "Approved listings are public"
  on public.listings for select to anon, authenticated
  using (
    status in ('approved', 'sold')
    or created_by = (select auth.uid())
    or (select public.has_staff_role())
  );

drop policy if exists "Users submit pending listings" on public.listings;
create policy "Users submit pending listings"
  on public.listings for insert to authenticated
  with check (
    created_by = (select auth.uid())
    and status = 'pending'
    and (select public.is_active_user())
  );

drop policy if exists "Staff manage listings" on public.listings;
create policy "Staff manage listings"
  on public.listings for update to authenticated
  using ((select public.has_staff_role()))
  with check ((select public.has_staff_role()));

drop policy if exists "Staff delete listings" on public.listings;
create policy "Staff delete listings"
  on public.listings for delete to authenticated
  using ((select public.has_staff_role()));

drop policy if exists "Owners update own listings" on public.listings;
create policy "Owners update own listings"
  on public.listings for update to authenticated
  using (
    created_by = (select auth.uid())
    and status in ('pending', 'approved')
    and (select public.is_active_user())
  )
  with check (
    created_by = (select auth.uid())
    and status = 'pending'
    and (select public.is_active_user())
  );

drop policy if exists "Owners delete own listings" on public.listings;
create policy "Owners delete own listings"
  on public.listings for delete to authenticated
  using (
    created_by = (select auth.uid())
    and (select public.is_active_user())
  );

drop policy if exists "Users read own orders and staff read all" on public.orders;
create policy "Users read own orders and staff read all"
  on public.orders for select to authenticated
  using (user_id = (select auth.uid()) or (select public.has_staff_role()));

drop policy if exists "Users create own orders" on public.orders;
create policy "Users create own orders"
  on public.orders for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and status = 'قيد المراجعة'
    and (select public.is_active_user())
  );

drop policy if exists "Staff update orders" on public.orders;
create policy "Staff update orders"
  on public.orders for update to authenticated
  using ((select public.has_staff_role()))
  with check ((select public.has_staff_role()));

drop policy if exists "Users manage own favorites" on public.favorites;
create policy "Users manage own favorites"
  on public.favorites for all to authenticated
  using (
    user_id = (select auth.uid())
    and (select public.is_active_user())
  )
  with check (
    user_id = (select auth.uid())
    and (select public.is_active_user())
  );

drop policy if exists "Users manage own cart" on public.cart_items;
create policy "Users manage own cart"
  on public.cart_items for all to authenticated
  using (
    user_id = (select auth.uid())
    and (select public.is_active_user())
  )
  with check (
    user_id = (select auth.uid())
    and (select public.is_active_user())
  );

drop policy if exists "Users manage own addresses" on public.addresses;
create policy "Users manage own addresses"
  on public.addresses for all to authenticated
  using (
    user_id = (select auth.uid())
    and (select public.is_active_user())
  )
  with check (
    user_id = (select auth.uid())
    and (select public.is_active_user())
  );

drop policy if exists "Participants read conversations"
  on public.conversations;
create policy "Participants read conversations"
  on public.conversations for select to authenticated
  using (
    (select auth.uid()) in (buyer_id, seller_id)
    and (select public.is_active_user())
  );

drop policy if exists "Users read their conversation settings"
  on public.conversation_settings;
create policy "Users read their conversation settings"
  on public.conversation_settings for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users read their own blocks" on public.blocked_users;
create policy "Users read their own blocks"
  on public.blocked_users for select to authenticated
  using (blocker_id = (select auth.uid()));

drop policy if exists "Public read active system announcements"
  on public.system_announcements;
create policy "Public read active system announcements"
  on public.system_announcements for select to anon, authenticated
  using (is_active);

drop policy if exists "Staff manage system announcements"
  on public.system_announcements;
create policy "Staff manage system announcements"
  on public.system_announcements for all to authenticated
  using ((select public.has_staff_role()))
  with check ((select public.has_staff_role()));

drop policy if exists "Users read own notifications"
  on public.user_notifications;
create policy "Users read own notifications"
  on public.user_notifications for select to authenticated
  using (
    user_id = (select auth.uid())
    and (select public.is_active_user())
  );

drop policy if exists "Users mark own notifications read"
  on public.user_notifications;
create policy "Users mark own notifications read"
  on public.user_notifications for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "Users manage own preferences" on public.user_preferences;
create policy "Users manage own preferences"
  on public.user_preferences for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "Public read exchange rates" on public.exchange_rates;
create policy "Public read exchange rates"
  on public.exchange_rates for select to anon, authenticated
  using (true);

drop policy if exists "Participants read conversation messages"
  on public.messages;
create policy "Participants read conversation messages"
  on public.messages for select to authenticated
  using (
    exists (
      select 1
      from public.conversations c
      where c.id = conversation_id
        and (select auth.uid()) in (c.buyer_id, c.seller_id)
        and not exists (
          select 1
          from public.blocked_users b
          where (b.blocker_id = c.buyer_id and b.blocked_id = c.seller_id)
             or (b.blocker_id = c.seller_id and b.blocked_id = c.buyer_id)
        )
    )
    and (select public.is_active_user())
  );

drop policy if exists "Participants send conversation messages"
  on public.messages;
create policy "Participants send conversation messages"
  on public.messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and message_type in ('text', 'image', 'audio', 'file')
    and (select public.is_active_user())
    and exists (
      select 1
      from public.conversations c
      where c.id = conversation_id
        and (select auth.uid()) in (c.buyer_id, c.seller_id)
        and not exists (
          select 1
          from public.blocked_users b
          where (b.blocker_id = c.buyer_id and b.blocked_id = c.seller_id)
             or (b.blocker_id = c.seller_id and b.blocked_id = c.buyer_id)
        )
    )
  );

drop policy if exists "Users read own support messages and staff read all"
  on public.support_messages;
create policy "Users read own support messages and staff read all"
  on public.support_messages for select to authenticated
  using (
   (user_id = (select auth.uid()) or (select public.has_staff_role()))
   and (select public.is_active_user())
  );

drop policy if exists "Users and staff send support messages"
  on public.support_messages;
create policy "Users and staff send support messages"
  on public.support_messages for insert to authenticated
  with check (
   sender_id = (select auth.uid())
   and (select public.is_active_user())
   and (
     user_id = (select auth.uid())
     or (select public.has_staff_role())
   )
  );

drop policy if exists "Users create reports for active listings" on public.reports;
create policy "Users create reports for active listings"
  on public.reports for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and status = 'open'
    and (select public.is_active_user())
    and exists (
      select 1 from public.listings l
      where l.id = listing_id and l.status = 'approved'
    )
  );

drop policy if exists "Staff read reports" on public.reports;
create policy "Staff read reports"
  on public.reports for select to authenticated
  using ((select public.has_staff_role()));

drop policy if exists "Public read seller reviews" on public.seller_reviews;
create policy "Public read seller reviews"
  on public.seller_reviews for select to anon, authenticated
  using (true);

drop policy if exists "Users review other sellers" on public.seller_reviews;
create policy "Users review other sellers"
  on public.seller_reviews for insert to authenticated
  with check (
    reviewer_id = (select auth.uid())
    and seller_id <> (select auth.uid())
    and (select public.is_active_user())
    and exists (
      select 1
      from public.listings l
      where l.id = listing_id
        and l.created_by = seller_id
        and l.status in ('approved', 'sold')
    )
  );

create or replace function public.get_my_conversations()
returns table (
  conversation_id uuid,
  listing_id text,
  buyer_id uuid,
  seller_id uuid,
  listing_title text,
  listing_image_url text,
  other_user_id uuid,
  other_user_name text,
  other_avatar_url text,
  other_is_verified boolean,
  last_message text,
  last_message_type text,
  last_message_at timestamptz,
  unread_count integer,
  is_favorite boolean,
  is_selling boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    c.id,
    c.listing_id,
    c.buyer_id,
    c.seller_id,
    l.title,
    l.image_url,
    other_profile.id,
    coalesce(
      nullif(btrim(other_profile.full_name), ''),
      nullif(split_part(other_profile.email, '@', 1), ''),
      'مستخدم سوقك'
    ),
    coalesce(other_profile.avatar_url, ''),
    coalesce(other_profile.is_verified, false),
    coalesce(latest_message.body, c.last_message, ''),
    coalesce(latest_message.message_type, 'user'),
    coalesce(latest_message.created_at, c.updated_at),
    coalesce(settings.unread_count, 0),
    coalesce(settings.is_favorite, false),
    c.seller_id = (select auth.uid())
  from public.conversations c
  join public.listings l on l.id = c.listing_id
  join public.profiles other_profile
    on other_profile.id = case
      when c.buyer_id = (select auth.uid()) then c.seller_id
      else c.buyer_id
    end
  left join public.conversation_settings settings
    on settings.conversation_id = c.id
   and settings.user_id = (select auth.uid())
  left join lateral (
    select m.body, m.message_type, m.created_at
    from public.messages m
    where m.conversation_id = c.id
    order by m.created_at desc
    limit 1
  ) latest_message on true
  where (select auth.uid()) in (c.buyer_id, c.seller_id)
    and (select public.is_active_user())
    and coalesce(settings.hidden_at, null) is null
    and not exists (
      select 1
      from public.blocked_users b
      where (b.blocker_id = c.buyer_id and b.blocked_id = c.seller_id)
         or (b.blocker_id = c.seller_id and b.blocked_id = c.buyer_id)
    )
  order by coalesce(latest_message.created_at, c.updated_at) desc;
$$;

create or replace function public.toggle_conversation_favorite(
  target_conversation_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  favorite_state boolean;
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;
  if not exists (
    select 1 from public.conversations c
    where c.id = target_conversation_id
      and current_user_id in (c.buyer_id, c.seller_id)
  ) then
    raise exception 'Conversation not found';
  end if;

  insert into public.conversation_settings (conversation_id, user_id)
  values (target_conversation_id, current_user_id)
  on conflict (conversation_id, user_id) do nothing;
  update public.conversation_settings s
  set is_favorite = not s.is_favorite
  where s.conversation_id = target_conversation_id
    and s.user_id = current_user_id
  returning s.is_favorite into favorite_state;

  update public.conversations c
  set is_favorite = favorite_state
  where c.id = target_conversation_id;
  return favorite_state;
end;
$$;

create or replace function public.hide_conversation(
  target_conversation_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;
  if not exists (
    select 1 from public.conversations c
    where c.id = target_conversation_id
      and current_user_id in (c.buyer_id, c.seller_id)
  ) then
    raise exception 'Conversation not found';
  end if;
  insert into public.conversation_settings (
    conversation_id, user_id, hidden_at
  )
  values (target_conversation_id, current_user_id, now())
  on conflict (conversation_id, user_id)
  do update set hidden_at = excluded.hidden_at;
end;
$$;

create or replace function public.mark_conversation_read(
  target_conversation_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;
  if not exists (
    select 1 from public.conversations c
    where c.id = target_conversation_id
      and current_user_id in (c.buyer_id, c.seller_id)
  ) then
    raise exception 'Conversation not found';
  end if;
  insert into public.conversation_settings (
    conversation_id, user_id, unread_count, last_read_at
  )
  values (target_conversation_id, current_user_id, 0, now())
  on conflict (conversation_id, user_id)
  do update set unread_count = 0, last_read_at = excluded.last_read_at;
  update public.conversations c
  set unread_count = (
    select coalesce(sum(s.unread_count), 0)::integer
    from public.conversation_settings s
    where s.conversation_id = target_conversation_id
  )
  where c.id = target_conversation_id;
end;
$$;

create or replace function public.report_and_block_conversation(
  target_conversation_id uuid,
  target_reason text,
  target_details text default ''
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  other_user_id uuid;
  target_listing_id text;
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;
  if char_length(btrim(target_reason)) not between 2 and 120 then
    raise exception 'Report reason must contain 2 to 120 characters';
  end if;
  select c.listing_id,
         case when c.buyer_id = current_user_id then c.seller_id
              else c.buyer_id end
  into target_listing_id, other_user_id
  from public.conversations c
  where c.id = target_conversation_id
    and current_user_id in (c.buyer_id, c.seller_id);
  if other_user_id is null then
    raise exception 'Conversation not found';
  end if;

  insert into public.blocked_users (blocker_id, blocked_id)
  values (current_user_id, other_user_id)
  on conflict (blocker_id, blocked_id) do nothing;
  insert into public.reports (
    listing_id, conversation_id, reporter_id, reason, details
  )
  values (
    target_listing_id, target_conversation_id, current_user_id,
    btrim(target_reason), left(btrim(coalesce(target_details, '')), 2000)
  );
end;
$$;

create or replace function public.notify_conversation_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_conversation public.conversations%rowtype;
  recipient_id uuid;
  notification_kind text;
  notification_title text;
  notification_body text;
  should_notify boolean;
begin
  select c.* into target_conversation
  from public.conversations c
  where c.id = new.conversation_id;
  if target_conversation.id is null then
    return new;
  end if;
  recipient_id := case
    when new.sender_id = target_conversation.buyer_id
      then target_conversation.seller_id
    else target_conversation.buyer_id
  end;
  notification_kind := case
    when new.message_type = 'system'
      and new.body ilike '%إظهار رقم هاتف%'
      then 'phone_reveal'
    else 'new_message'
  end;
  notification_title := case
    when notification_kind = 'phone_reveal' then 'إظهار رقم الهاتف'
    else 'رسالة جديدة'
  end;
  notification_body := case
    when new.message_type = 'image' then 'أرسل صورة'
    else left(new.body, 500)
  end;

  insert into public.conversation_settings (
    conversation_id, user_id, unread_count
  )
  values (new.conversation_id, recipient_id, 1)
  on conflict (conversation_id, user_id)
  do update set unread_count =
    public.conversation_settings.unread_count + 1;

  update public.conversations c
  set last_message = notification_body,
      updated_at = new.created_at,
      unread_count = (
        select coalesce(sum(s.unread_count), 0)::integer
        from public.conversation_settings s
        where s.conversation_id = new.conversation_id
      )
  where c.id = new.conversation_id;

  select case
    when notification_kind = 'phone_reveal'
      then coalesce(p.phone_reveal_notifications, true)
    else coalesce(p.chat_notifications, true)
  end
  into should_notify
  from public.user_preferences p
  where p.user_id = recipient_id;
  if should_notify is distinct from false then
    insert into public.user_notifications (
      user_id, notification_type, title, body, conversation_id, listing_id
    )
    values (
      recipient_id, notification_kind, notification_title,
      notification_body, new.conversation_id, target_conversation.listing_id
    );
  end if;
  return new;
end;
$$;

drop trigger if exists messages_notify_conversation_activity
  on public.messages;
create trigger messages_notify_conversation_activity
  after insert on public.messages
  for each row execute function public.notify_conversation_message();

create or replace function public.notify_listing_status_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    insert into public.user_notifications (
      user_id, notification_type, title, body, listing_id
    )
    select new.created_by, 'listing_update', 'تحديث الإعلان',
      'تم تحديث حالة إعلانك «' || left(new.title, 300) || '» إلى '
      || case new.status
        when 'approved' then 'مقبول'
        when 'rejected' then 'مرفوض'
        when 'sold' then 'تم البيع'
        else 'قيد المراجعة'
      end,
      new.id
    where coalesce((
      select p.listing_updates
      from public.user_preferences p
      where p.user_id = new.created_by
    ), true);
  end if;
  return new;
end;
$$;

drop trigger if exists listings_notify_status_update on public.listings;
create trigger listings_notify_status_update
  after update of status on public.listings
  for each row execute function public.notify_listing_status_update();

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;

  delete from public.profiles
  where id = current_user_id;

  delete from auth.users
  where id = current_user_id;
end;
$$;

create or replace function public.get_or_create_conversation(
  target_listing_id text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  target_seller_id uuid;
  conversation_id uuid;
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;

  select l.created_by
  into target_seller_id
  from public.listings l
  where l.id = target_listing_id
    and l.status = 'approved';

  if target_seller_id is null then
    raise exception 'Approved listing not found';
  end if;
  if target_seller_id = current_user_id then
    raise exception 'Cannot message your own listing';
  end if;
  if exists (
    select 1
    from public.blocked_users b
    where (b.blocker_id = current_user_id and b.blocked_id = target_seller_id)
       or (b.blocker_id = target_seller_id and b.blocked_id = current_user_id)
  ) then
    raise exception 'Messaging is unavailable for this user';
  end if;

  insert into public.conversations (listing_id, buyer_id, seller_id)
  values (target_listing_id, current_user_id, target_seller_id)
  on conflict (listing_id, buyer_id)
    do update set buyer_id = excluded.buyer_id
  returning id into conversation_id;

  insert into public.conversation_settings (conversation_id, user_id)
  values
    (conversation_id, current_user_id),
    (conversation_id, target_seller_id)
  on conflict (conversation_id, user_id) do nothing;

  return conversation_id;
end;
$$;

create or replace function public.reveal_seller_phone(
  target_listing_id text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  target_seller_id uuid;
  target_listing_title text;
  target_buyer_name text;
  target_conversation_id uuid;
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;

  select l.created_by, l.title
  into target_seller_id, target_listing_title
  from public.listings l
  where l.id = target_listing_id
    and l.status = 'approved';

  if target_seller_id is null then
    raise exception 'Approved listing not found';
  end if;
  if target_seller_id = current_user_id then
    raise exception 'Cannot reveal your own listing phone';
  end if;

  insert into public.seller_phone_reveals (listing_id, buyer_id)
  values (target_listing_id, current_user_id)
  on conflict (listing_id, buyer_id) do nothing;
  if not found then
    return;
  end if;

  select coalesce(
    nullif(btrim(p.full_name), ''),
    nullif(split_part(p.email, '@', 1), ''),
    'مشتري'
  )
  into target_buyer_name
  from public.profiles p
  where p.id = current_user_id;

  target_conversation_id :=
    public.get_or_create_conversation(target_listing_id);

  insert into public.messages (
    conversation_id,
    sender_id,
    body,
    message_type
  )
  values (
    target_conversation_id,
    current_user_id,
    'قام ' || left(coalesce(target_buyer_name, 'مشتري'), 100)
      || ' بإظهار رقم هاتفك للتواصل بخصوص إعلان: '
      || left(target_listing_title, 500),
    'system'
  );
end;
$$;

create or replace function public.set_profile_active(
  target_user_id uuid,
  active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.has_staff_role() then
    raise exception 'Staff access required';
  end if;
  update public.profiles
  set is_active = active
  where id = target_user_id;
end;
$$;

create or replace function public.moderate_listing(
  target_listing_id text,
  target_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.has_staff_role() then
    raise exception 'Staff access required';
  end if;
  if target_status not in ('approved', 'rejected') then
    raise exception 'Invalid listing status';
  end if;
  update public.listings
  set status = target_status
  where id = target_listing_id;
end;
$$;

create or replace function public.set_listing_featured(
  target_listing_id text,
  featured boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.has_staff_role() then
    raise exception 'Staff access required';
  end if;
  update public.listings
  set is_featured = featured
  where id = target_listing_id;
  if not found then
    raise exception 'Listing not found';
  end if;
end;
$$;

create or replace function public.set_report_status(
  target_report_id uuid,
  target_status text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.has_staff_role() then
    raise exception 'Staff access required';
  end if;
  if target_status not in ('reviewed', 'dismissed') then
    raise exception 'Invalid report status';
  end if;
  update public.reports
  set status = target_status
  where id = target_report_id;
  if not found then
    raise exception 'Report not found';
  end if;
end;
$$;

drop function if exists public.create_order_from_cart();
drop function if exists public.set_order_status(uuid, text);
revoke all on function public.set_profile_active(uuid, boolean) from public;
revoke all on function public.moderate_listing(text, text) from public;
revoke all on function public.set_listing_featured(text, boolean) from public;
revoke all on function public.set_report_status(uuid, text) from public;
revoke all on function public.get_or_create_conversation(text) from public;
revoke all on function public.delete_my_account() from public;
revoke all on function public.reveal_seller_phone(text) from public;
revoke all on function public.get_my_conversations() from public;
revoke all on function public.toggle_conversation_favorite(uuid) from public;
revoke all on function public.hide_conversation(uuid) from public;
revoke all on function public.mark_conversation_read(uuid) from public;
revoke all on function public.report_and_block_conversation(uuid, text, text) from public;
grant execute on function public.set_profile_active(uuid, boolean) to authenticated;
grant execute on function public.moderate_listing(text, text) to authenticated;
grant execute on function public.set_listing_featured(text, boolean)
  to authenticated;
grant execute on function public.set_report_status(uuid, text)
  to authenticated;
grant execute on function public.get_or_create_conversation(text)
  to authenticated;
grant execute on function public.delete_my_account() to authenticated;
grant execute on function public.reveal_seller_phone(text) to authenticated;
grant execute on function public.get_my_conversations() to authenticated;
grant execute on function public.toggle_conversation_favorite(uuid)
  to authenticated;
grant execute on function public.hide_conversation(uuid) to authenticated;
grant execute on function public.mark_conversation_read(uuid) to authenticated;
grant execute on function public.report_and_block_conversation(uuid, text, text)
  to authenticated;
grant execute on function public.search_listings(
  text, text, text, text, bigint, bigint, text, text, text, text
) to anon, authenticated;
grant execute on function public.get_public_seller_profile(uuid)
  to anon, authenticated;
grant execute on function public.mark_listing_sold(text) to authenticated;

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'support_messages'
  ) then
    alter publication supabase_realtime add table public.support_messages;
  end if;
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'conversations'
  ) then
    alter publication supabase_realtime add table public.conversations;
  end if;
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'user_notifications'
  ) then
    alter publication supabase_realtime add table public.user_notifications;
  end if;
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'system_announcements'
  ) then
    alter publication supabase_realtime add table public.system_announcements;
  end if;
end;
$$;

insert into storage.buckets (id, name, public)
values ('listing-images', 'listing-images', true)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('chat-images', 'chat-images', false)
on conflict (id) do update set public = false;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'chat-media',
  'chat-media',
  false,
  26214400,
  array[
    'audio/*','application/pdf','application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.ms-powerpoint',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'text/plain','image/jpeg','image/png','image/webp'
  ]
)
on conflict (id) do update
set public = false,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Conversation participants upload chat images"
  on storage.objects;
create policy "Conversation participants upload chat images"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[2]
        and (select auth.uid()) in (c.buyer_id, c.seller_id)
        and not exists (
          select 1
          from public.blocked_users b
          where (b.blocker_id = c.buyer_id and b.blocked_id = c.seller_id)
             or (b.blocker_id = c.seller_id and b.blocked_id = c.buyer_id)
        )
    )
    and (select public.is_active_user())
  );

drop policy if exists "Conversation participants read chat images"
  on storage.objects;
create policy "Conversation participants read chat images"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'chat-images'
    and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[2]
        and (select auth.uid()) in (c.buyer_id, c.seller_id)
    )
  );

drop policy if exists "Owners delete chat images" on storage.objects;
create policy "Owners delete chat images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'chat-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Conversation participants upload chat media"
  on storage.objects;
create policy "Conversation participants upload chat media"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat-media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[2]
        and (select auth.uid()) in (c.buyer_id, c.seller_id)
        and not exists (
          select 1
          from public.blocked_users b
          where (b.blocker_id = c.buyer_id and b.blocked_id = c.seller_id)
             or (b.blocker_id = c.seller_id and b.blocked_id = c.buyer_id)
        )
    )
    and (select public.is_active_user())
  );

drop policy if exists "Conversation participants read chat media"
  on storage.objects;
create policy "Conversation participants read chat media"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'chat-media'
    and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[2]
        and (select auth.uid()) in (c.buyer_id, c.seller_id)
    )
  );

drop policy if exists "Owners delete chat media" on storage.objects;
create policy "Owners delete chat media"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'chat-media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Authenticated users upload listing images"
  on storage.objects;
create policy "Authenticated users upload listing images"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'listing-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select public.is_active_user())
  );

drop policy if exists "Listing images are public" on storage.objects;
create policy "Listing images are public"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'listing-images');

drop policy if exists "Owners delete listing images" on storage.objects;
create policy "Owners delete listing images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'listing-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select public.is_active_user())
  );

drop policy if exists "Users delete their listing images"
  on storage.objects;
create policy "Users delete their listing images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'listing-images'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and (select public.is_active_user())
  );

drop policy if exists "Staff delete listing images" on storage.objects;
create policy "Staff delete listing images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'listing-images'
    and (select public.has_staff_role())
  );

create table if not exists public.service_catalog (
  id text primary key,
  title text not null,
  description text not null,
  price numeric(12,2) not null check (price >= 0),
  currency text not null default 'USD',
  kind text not null check (kind in ('listing_boost', 'subscription', 'verification')),
  duration_days integer not null check (duration_days > 0),
  is_active boolean not null default true
);

create table if not exists public.payment_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  listing_id text references public.listings (id) on delete set null,
  service_id text not null references public.service_catalog (id),
  provider text not null,
  currency text not null,
  amount numeric(12,2) not null check (amount >= 0),
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'failed', 'refunded', 'cancelled')),
  provider_reference text,
  created_at timestamptz not null default now(),
  paid_at timestamptz,
  updated_at timestamptz not null default now()
);

create table if not exists public.listing_boosts (
  id uuid primary key default gen_random_uuid(),
  listing_id text not null references public.listings (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  payment_order_id uuid references public.payment_orders (id),
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  unique (listing_id)
);

create index if not exists payment_orders_user_created_idx
  on public.payment_orders (user_id, created_at desc);
create index if not exists listing_boosts_active_idx
  on public.listing_boosts (listing_id, ends_at);

alter table public.service_catalog enable row level security;
alter table public.payment_orders enable row level security;
alter table public.listing_boosts enable row level security;

grant select on public.service_catalog to anon, authenticated;
grant select, insert on public.payment_orders to authenticated;
grant select on public.listing_boosts to anon, authenticated;

drop policy if exists "Public service catalog" on public.service_catalog;
create policy "Public service catalog"
  on public.service_catalog for select
  using (is_active);

drop policy if exists "Users read own payment orders" on public.payment_orders;
create policy "Users read own payment orders"
  on public.payment_orders for select to authenticated
  using (
    user_id = (select auth.uid())
    or (select public.has_staff_role())
  );

drop policy if exists "Users create own payment orders" on public.payment_orders;
create policy "Users create own payment orders"
  on public.payment_orders for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and status = 'pending'
    and (select public.is_active_user())
  );

drop policy if exists "Active public listing boosts" on public.listing_boosts;
create policy "Active public listing boosts"
  on public.listing_boosts for select
  using (ends_at > now());

insert into public.service_catalog
  (id, title, description, price, currency, kind, duration_days)
values
  ('listing-boost-7', 'تمييز إعلان لمدة 7 أيام', 'ظهور أعلى في نتائج البحث والتصفح', 19.00, 'SAR', 'listing_boost', 7),
  ('listing-boost-30', 'تمييز إعلان لمدة 30 يوماً', 'أعلى ظهور وحالة مميزة لمدة شهر', 49.00, 'SAR', 'listing_boost', 30),
  ('seller-verified', 'شارة بائع موثوق لمدة سنة', 'شارة توثيق للبائع لمدة سنة كاملة', 29.00, 'SAR', 'verification', 365)
on conflict (id) do update set
  title = excluded.title,
  description = excluded.description,
  price = excluded.price,
  currency = excluded.currency,
  kind = excluded.kind,
  duration_days = excluded.duration_days,
  is_active = true;
update public.service_catalog
set is_active = false
where id = 'seller-pro-month';

create or replace function public.create_service_payment(
  target_service_id text,
  target_listing_id text default null,
  target_provider text default 'checkout'
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
  service_row public.service_catalog%rowtype;
  created_payment_id uuid;
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;

  select * into service_row
  from public.service_catalog
  where id = target_service_id and is_active;
  if not found then
    raise exception 'Service unavailable';
  end if;

  if target_listing_id is not null then
    if not exists (
      select 1 from public.listings
      where id = target_listing_id
        and created_by = current_user_id
        and status = 'approved'
    ) then
      raise exception 'Only approved owned listings can be boosted';
    end if;
  end if;

  if target_provider not in (
    'checkout', 'stripe', 'paypal', 'apple_pay', 'google_pay',
    'cryptocurrency', 'stc_pay', 'onecash', 'jeeb', 'flousak', 'cash_krimee'
  ) then
    raise exception 'Invalid payment provider';
  end if;

  insert into public.payment_orders (
    user_id, listing_id, service_id, provider, currency, amount
  ) values (
    current_user_id, target_listing_id, target_service_id,
    target_provider, service_row.currency, service_row.price
  ) returning id into created_payment_id;

  return created_payment_id;
end;
$$;

revoke all on function public.create_service_payment(text, text, text) from public;
grant execute on function public.create_service_payment(text, text, text)
  to authenticated;

create or replace function public.activate_paid_service(
  target_payment_id uuid,
  provider_reference text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  payment_row public.payment_orders%rowtype;
  service_row public.service_catalog%rowtype;
begin
  if not public.has_staff_role() then
    raise exception 'Staff access required';
  end if;

  select * into payment_row
  from public.payment_orders
  where id = target_payment_id
  for update;
  if not found then
    raise exception 'Payment order not found';
  end if;

  select * into service_row
  from public.service_catalog
  where id = payment_row.service_id;

  update public.payment_orders
  set status = 'paid',
      provider_reference = coalesce(provider_reference, payment_row.provider_reference),
      paid_at = now(),
      updated_at = now()
  where id = target_payment_id;

  if service_row.kind = 'listing_boost' and payment_row.listing_id is not null then
    insert into public.listing_boosts (
      listing_id, user_id, payment_order_id, starts_at, ends_at
    ) values (
      payment_row.listing_id, payment_row.user_id, target_payment_id,
      now(), now() + make_interval(days => service_row.duration_days)
    )
    on conflict (listing_id) do update set
      ends_at = greatest(public.listing_boosts.ends_at, now())
        + make_interval(days => service_row.duration_days),
      payment_order_id = target_payment_id,
      starts_at = now();

    update public.listings
    set is_featured = true
    where id = payment_row.listing_id;
  end if;
end;
$$;

revoke all on function public.activate_paid_service(uuid, text) from public;
grant execute on function public.activate_paid_service(uuid, text)
  to authenticated;

create or replace function public.cancel_service_payment(
  target_payment_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := (select auth.uid());
begin
  if current_user_id is null or not public.is_active_user() then
    raise exception 'Active sign-in required';
  end if;

  update public.payment_orders
  set status = 'cancelled',
      updated_at = now()
  where id = target_payment_id
    and user_id = current_user_id
    and status = 'pending';

  if not found then
    raise exception 'Pending payment order not found';
  end if;
end;
$$;

revoke all on function public.cancel_service_payment(uuid) from public;
grant execute on function public.cancel_service_payment(uuid) to authenticated;
