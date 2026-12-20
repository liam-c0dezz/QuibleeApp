-- Quiblee — initial schema.
-- Plain logic:
--   * Every row belongs to one user (user_id = auth.users.id).
--   * Row Level Security: a user can only see and change their own rows.
--   * entitlements and usage_counters are read-only to the user; only the
--     service role (Edge Functions) or security-definer triggers write them.
--   * Free users get 3 plans in their lifetime (free_plan_limit()). A trigger on
--     `plans` enforces it inside the database, so no client can skip it.

begin;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type public.reel_platform    as enum ('instagram', 'tiktok', 'youtube', 'other');
create type public.reel_status      as enum ('captured', 'quizzed', 'planned', 'waiting', 'archived');
create type public.plan_intensity   as enum ('light', 'steady', 'full');
create type public.step_anchor      as enum ('morning', 'midday', 'afternoon', 'evening', 'night', 'anytime');
create type public.entitlement_tier as enum ('free', 'plus');

-- ---------------------------------------------------------------------------
-- updated_at helper
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------
create table public.profiles (
  id              uuid primary key references auth.users (id) on delete cascade,
  display_name    text check (display_name is null or char_length(display_name) between 1 and 60),
  timezone        text not null default 'UTC' check (char_length(timezone) between 1 and 64),
  onboarding_done boolean not null default false,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create trigger profiles_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- areas (life areas)
-- ---------------------------------------------------------------------------
create table public.areas (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  key         text not null check (key ~ '^[a-z][a-z0-9_]{0,31}$'),
  title       text not null check (char_length(title) between 1 and 40),
  color_index smallint not null default 0 check (color_index between 0 and 11),
  sort        smallint not null default 0 check (sort between 0 and 999),
  created_at  timestamptz not null default now(),
  unique (user_id, key),
  unique (id, user_id)            -- target for composite FKs (ownership integrity)
);
create index areas_user_id_idx on public.areas (user_id);

-- ---------------------------------------------------------------------------
-- reels
-- ---------------------------------------------------------------------------
create table public.reels (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  url           text not null check (char_length(url) between 8 and 2048),
  platform      public.reel_platform not null default 'other',
  external_id   text check (external_id is null or char_length(external_id) between 1 and 64),
  author        text check (author is null or char_length(author) <= 200),
  caption       text check (caption is null or char_length(caption) <= 2200),
  thumbnail_url text check (thumbnail_url is null or (char_length(thumbnail_url) <= 2048 and thumbnail_url like 'https://%')),
  user_note     text check (user_note is null or char_length(user_note) <= 500),
  status        public.reel_status not null default 'captured',
  importance    smallint check (importance is null or importance between 0 and 100),
  intensity     public.plan_intensity,
  area_id       uuid,
  quiz          jsonb check (quiz is null or jsonb_typeof(quiz) = 'object'),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  unique (id, user_id),
  foreign key (area_id, user_id) references public.areas (id, user_id)
    on delete set null (area_id)
);
create index reels_user_id_idx      on public.reels (user_id);
create index reels_area_id_idx      on public.reels (area_id);
create index reels_user_created_idx on public.reels (user_id, created_at desc);
-- one row per user per platform video (sharing the same reel twice returns the first row)
create unique index reels_user_platform_external_uidx
  on public.reels (user_id, platform, external_id) where external_id is not null;
create trigger reels_updated_at before update on public.reels
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- plans
-- ---------------------------------------------------------------------------
create table public.plans (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  reel_id    uuid not null,
  title      text not null check (char_length(title) between 1 and 120),
  summary    text not null default '' check (char_length(summary) <= 600),
  created_at timestamptz not null default now(),
  unique (id, user_id),
  unique (reel_id),               -- one plan per reel
  foreign key (reel_id, user_id) references public.reels (id, user_id) on delete cascade
);
create index plans_user_id_idx on public.plans (user_id);
-- plans_reel_id is covered by the unique (reel_id) index.

-- ---------------------------------------------------------------------------
-- plan_steps
-- ---------------------------------------------------------------------------
-- frequency shape: {"kind":"daily"} | {"kind":"weekdays","days":[1..7]} | {"kind":"times_per_week","count":1..7}
create or replace function public.is_valid_frequency(f jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  k text;
  d jsonb;
begin
  if f is null then return true; end if;
  if jsonb_typeof(f) <> 'object' then return false; end if;
  k := f->>'kind';
  if k = 'daily' then
    return (f - 'kind') = '{}'::jsonb;
  elsif k = 'weekdays' then
    if jsonb_typeof(f->'days') is distinct from 'array'
       or jsonb_array_length(f->'days') not between 1 and 7 then
      return false;
    end if;
    for d in select value from jsonb_array_elements(f->'days') loop
      if jsonb_typeof(d) <> 'number' or (d::text)::numeric not in (1,2,3,4,5,6,7) then
        return false;
      end if;
    end loop;
    return (f - 'kind' - 'days') = '{}'::jsonb;
  elsif k = 'times_per_week' then
    return jsonb_typeof(f->'count') is not distinct from 'number'
       and (f->>'count')::numeric in (1,2,3,4,5,6,7)
       and (f - 'kind' - 'count') = '{}'::jsonb;
  end if;
  return false;
end;
$$;

create table public.plan_steps (
  id               uuid primary key default gen_random_uuid(),
  plan_id          uuid not null,
  user_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  sort             smallint not null default 0 check (sort between 0 and 99),
  title            text not null check (char_length(title) between 1 and 120),
  detail           text not null default '' check (char_length(detail) <= 600),
  anchor           public.step_anchor not null default 'anytime',
  start_minute     smallint check (start_minute is null or start_minute between 0 and 1439),
  duration_minutes smallint not null default 5 check (duration_minutes between 1 and 240),
  is_habit         boolean not null default false,
  -- always present (the Swift model is non-optional); only read when is_habit is true
  frequency        jsonb not null default '{"kind":"daily"}'::jsonb check (public.is_valid_frequency(frequency)),
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  unique (id, user_id),
  foreign key (plan_id, user_id) references public.plans (id, user_id) on delete cascade
);
create index plan_steps_user_id_idx on public.plan_steps (user_id);
create index plan_steps_plan_id_idx on public.plan_steps (plan_id, sort);
create trigger plan_steps_updated_at before update on public.plan_steps
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- habit_logs
-- ---------------------------------------------------------------------------
create table public.habit_logs (
  id       uuid primary key default gen_random_uuid(),
  user_id  uuid not null default auth.uid() references auth.users (id) on delete cascade,
  step_id  uuid not null,
  log_date date not null,           -- the user's LOCAL day, "YYYY-MM-DD"
  done_at  timestamptz not null default now(),
  unique (step_id, log_date),
  foreign key (step_id, user_id) references public.plan_steps (id, user_id) on delete cascade,
  check (log_date between date '2020-01-01' and date '2100-01-01')
);
create index habit_logs_user_id_idx on public.habit_logs (user_id, log_date desc);
-- habit_logs.step_id is covered by the unique (step_id, log_date) index.

-- ---------------------------------------------------------------------------
-- entitlements (written by the service role only)
-- ---------------------------------------------------------------------------
create table public.entitlements (
  user_id                 uuid primary key references auth.users (id) on delete cascade,
  tier                    public.entitlement_tier not null default 'free',
  product_id              text check (product_id is null or char_length(product_id) <= 100),
  expires_at              timestamptz,  -- tier plus + null expires_at = lifetime
  original_transaction_id text unique check (original_transaction_id is null or char_length(original_transaction_id) <= 64),
  environment             text check (environment is null or environment in ('Production', 'Sandbox', 'Xcode', 'LocalTesting')),
  updated_at              timestamptz not null default now()
);
create trigger entitlements_updated_at before update on public.entitlements
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- usage_counters (written only by security-definer functions)
--   kind 'plans_lifetime' : period_start = 1970-01-01, never decremented
--   kind 'llm_daily'      : period_start = UTC day (rate limit for AI model calls)
--   kind 'ingest_daily'   : period_start = UTC day (rate limit for oEmbed calls)
-- ---------------------------------------------------------------------------
create table public.usage_counters (
  user_id      uuid not null references auth.users (id) on delete cascade,
  kind         text not null check (kind in ('plans_lifetime', 'llm_daily', 'ingest_daily')),
  period_start date not null,
  count        integer not null default 0 check (count >= 0),
  updated_at   timestamptz not null default now(),
  primary key (user_id, kind, period_start)
);
-- user_id is the leading column of the primary key, so it is indexed.

-- ---------------------------------------------------------------------------
-- Entitlement + free-tier logic
-- ---------------------------------------------------------------------------
create or replace function public.free_plan_limit()
returns integer
language sql
immutable
set search_path = ''
as $$ select 3 $$;

create or replace function public.has_active_plus(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.entitlements e
    where e.user_id = p_user
      and e.tier = 'plus'
      and (e.expires_at is null or e.expires_at > now())
  );
$$;

-- What the client shows on the paywall and the home screen: how many free plans remain.
create or replace function public.plan_allowance()
returns table (is_plus boolean, plans_used integer, free_limit integer, remaining integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_used integer;
  v_plus boolean;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  select coalesce(max(c.count), 0) into v_used
    from public.usage_counters c
   where c.user_id = v_uid and c.kind = 'plans_lifetime';
  v_plus := public.has_active_plus(v_uid);
  return query select
    v_plus,
    v_used,
    public.free_plan_limit(),
    case when v_plus then null::integer else greatest(public.free_plan_limit() - v_used, 0) end;
end;
$$;

-- BEFORE INSERT on plans: block when free and the lifetime allowance is used,
-- otherwise count the plan. Deleting a plan does NOT give the allowance back.
create or replace function public.enforce_plan_allowance()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_used integer;
begin
  -- serialise concurrent inserts for the same user
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 42));

  select c.count into v_used
    from public.usage_counters c
   where c.user_id = new.user_id and c.kind = 'plans_lifetime' and c.period_start = date '1970-01-01';
  v_used := coalesce(v_used, 0);

  if not public.has_active_plus(new.user_id) and v_used >= public.free_plan_limit() then
    raise exception 'free_limit_reached'
      using errcode = 'P0402', hint = 'Upgrade to Quiblee Plus to plan more reels.';
  end if;

  insert into public.usage_counters as u (user_id, kind, period_start, count)
  values (new.user_id, 'plans_lifetime', date '1970-01-01', 1)
  on conflict (user_id, kind, period_start)
  do update set count = u.count + 1, updated_at = now();

  return new;
end;
$$;
create trigger plans_enforce_allowance before insert on public.plans
  for each row execute function public.enforce_plan_allowance();

-- Daily rate limit used by Edge Functions (AI model calls, oEmbed ingest).
-- Returns true if the call is allowed (and counts it); false if today's limit is reached.
create or replace function public.consume_daily_quota(p_kind text, p_limit integer)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := auth.uid();
  v_count integer;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if p_kind not in ('llm_daily', 'ingest_daily') or p_limit is null or p_limit < 1 or p_limit > 1000 then
    raise exception 'invalid_quota_request' using errcode = '22023';
  end if;
  insert into public.usage_counters as u (user_id, kind, period_start, count)
  values (v_uid, p_kind, (now() at time zone 'utc')::date, 1)
  on conflict (user_id, kind, period_start)
  do update set count = u.count + 1, updated_at = now()
  where u.count < p_limit
  returning u.count into v_count;
  return v_count is not null;
end;
$$;

-- ---------------------------------------------------------------------------
-- create_plan_with_steps: one transaction for plan + steps + reel status.
-- SECURITY INVOKER: runs as the caller, so RLS and the allowance trigger apply.
-- p_steps: array of {sort,title,detail,anchor,start_minute,duration_minutes,is_habit,frequency}
-- p_plan_id: optional client UUID for the plan (the app is local-first).
-- Returns the plan row with its steps nested as "steps".
-- ---------------------------------------------------------------------------
create or replace function public.create_plan_with_steps(
  p_reel_id uuid,
  p_title   text,
  p_summary text,
  p_steps   jsonb,
  p_plan_id uuid default null      -- optional client-generated id (local-first)
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_plan public.plans;
  v_step jsonb;
  v_steps jsonb;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  if jsonb_typeof(p_steps) is distinct from 'array'
     or jsonb_array_length(p_steps) not between 1 and 5 then
    raise exception 'invalid_steps' using errcode = '22023';
  end if;

  insert into public.plans (id, user_id, reel_id, title, summary)
  values (coalesce(p_plan_id, gen_random_uuid()), v_uid, p_reel_id, p_title, coalesce(p_summary, ''))
  returning * into v_plan;

  for v_step in select value from jsonb_array_elements(p_steps) loop
    insert into public.plan_steps
      (plan_id, user_id, sort, title, detail, anchor, start_minute, duration_minutes, is_habit, frequency)
    values (
      v_plan.id, v_uid,
      (v_step->>'sort')::smallint,
      v_step->>'title',
      coalesce(v_step->>'detail', ''),
      (v_step->>'anchor')::public.step_anchor,
      (v_step->>'start_minute')::smallint,
      (v_step->>'duration_minutes')::smallint,
      coalesce((v_step->>'is_habit')::boolean, false),
      case when jsonb_typeof(v_step->'frequency') = 'object' then v_step->'frequency' else '{"kind":"daily"}'::jsonb end
    );
  end loop;

  update public.reels set status = 'planned' where id = p_reel_id and user_id = v_uid;

  select coalesce(jsonb_agg(to_jsonb(s) order by s.sort), '[]'::jsonb) into v_steps
    from public.plan_steps s where s.plan_id = v_plan.id;

  return to_jsonb(v_plan) || jsonb_build_object('steps', v_steps);
end;
$$;
revoke all on function public.create_plan_with_steps(uuid, text, text, jsonb, uuid) from public, anon;
grant execute on function public.create_plan_with_steps(uuid, text, text, jsonb, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- New auth user -> profile + six default areas + free entitlement row
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id) values (new.id) on conflict (id) do nothing;

  insert into public.areas (user_id, key, title, color_index, sort)
  values
    (new.id, 'body',   'Body',   0, 0),
    (new.id, 'mind',   'Mind',   1, 1),
    (new.id, 'craft',  'Craft',  2, 2),
    (new.id, 'home',   'Home',   3, 3),
    (new.id, 'people', 'People', 4, 4),
    (new.id, 'play',   'Play',   5, 5)
  on conflict (user_id, key) do nothing;

  insert into public.entitlements (user_id, tier) values (new.id, 'free')
  on conflict (user_id) do nothing;

  return new;
end;
$$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.profiles       enable row level security;
alter table public.areas          enable row level security;
alter table public.reels          enable row level security;
alter table public.plans          enable row level security;
alter table public.plan_steps     enable row level security;
alter table public.habit_logs     enable row level security;
alter table public.entitlements   enable row level security;
alter table public.usage_counters enable row level security;

-- profiles: id is the user id. Insert happens via trigger; the user reads/updates own.
create policy profiles_select on public.profiles for select to authenticated
  using (id = (select auth.uid()));
create policy profiles_update on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Owner-only CRUD for user content tables.
create policy areas_all on public.areas for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy reels_all on public.reels for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy plans_all on public.plans for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy plan_steps_all on public.plan_steps for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy habit_logs_all on public.habit_logs for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Read-only to the user. No insert/update/delete policy => denied for authenticated.
create policy entitlements_select on public.entitlements for select to authenticated
  using (user_id = (select auth.uid()));
create policy usage_counters_select on public.usage_counters for select to authenticated
  using (user_id = (select auth.uid()));

-- Privileges: anon gets nothing; authenticated gets what RLS then narrows.
revoke all on all tables in schema public from anon;
revoke insert, update, delete on public.entitlements, public.usage_counters from authenticated;
revoke insert, delete on public.profiles from authenticated;
revoke all on function public.enforce_plan_allowance() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.has_active_plus(uuid) from public, anon, authenticated;
revoke all on function public.plan_allowance() from public, anon;
revoke all on function public.consume_daily_quota(text, integer) from public, anon;
grant execute on function public.plan_allowance() to authenticated;
grant execute on function public.consume_daily_quota(text, integer) to authenticated;

commit;
