-- Quiblee — passes replace "3 free plans, then Plus".
-- Plain logic:
--   * Saving reels stays free and unlimited. Writing a plan needs an active paid pass.
--   * Tiers: free (0 plans), starter (10 plans per UTC calendar month), unlimited (no cap).
--   * A paid tier is active only while expires_at is in the future. Every product is a
--     subscription, so a paid row without an expiry date is treated as NOT active.
--   * The old 'plus' tier had no cap, so existing 'plus' rows become 'unlimited'.
--   * Plans are counted in usage_counters (kind 'plans_monthly', period_start = first day of
--     the UTC month). The BEFORE INSERT trigger on plans is the real lock: no client, and no
--     direct REST insert, can skip it. Deleting a plan does not give the allowance back.
--   * The trigger refuses with SQLSTATE P0402 and message 'plan_locked:no_pass' or
--     'plan_locked:monthly_limit'; generate-plan turns that into a 402 plan_locked answer.
--   * Same rule as supabase/functions/_shared/allowance.ts and QuibleeCore PlanAllowance.
--   * Row level security is unchanged: entitlements and usage_counters stay read-only to users.

begin;

-- ---------------------------------------------------------------------------
-- Tier type: free / starter / unlimited
-- ---------------------------------------------------------------------------
create type public.pass_tier as enum ('free', 'starter', 'unlimited');

alter table public.entitlements alter column tier drop default;
alter table public.entitlements
  alter column tier type public.pass_tier
  using (case tier::text when 'plus' then 'unlimited' else tier::text end)::public.pass_tier;
alter table public.entitlements alter column tier set default 'free';

-- Functions that read the old type or the old rule go before the type itself.
drop trigger if exists plans_enforce_allowance on public.plans;
drop function if exists public.enforce_plan_allowance();
drop function if exists public.plan_allowance();
drop function if exists public.has_active_plus(uuid);
drop function if exists public.free_plan_limit();
drop type public.entitlement_tier;

-- ---------------------------------------------------------------------------
-- Usage counter kind for the monthly plan count
-- ---------------------------------------------------------------------------
alter table public.usage_counters drop constraint if exists usage_counters_kind_check;
alter table public.usage_counters add constraint usage_counters_kind_check
  check (kind in ('plans_lifetime', 'plans_monthly', 'llm_daily', 'ingest_daily'));

-- ---------------------------------------------------------------------------
-- Rule helpers
-- ---------------------------------------------------------------------------
create or replace function public.starter_monthly_plans()
returns integer
language sql
immutable
set search_path = ''
as $$ select 10 $$;

-- Plans per month for a tier; null means no cap.
create or replace function public.monthly_plan_limit(p_tier public.pass_tier)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case p_tier
    when 'unlimited' then null::integer
    when 'starter' then public.starter_monthly_plans()
    else 0
  end;
$$;

-- First day of the current UTC month: the period_start of the monthly counter.
create or replace function public.utc_month_start()
returns date
language sql
stable
set search_path = ''
as $$ select date_trunc('month', now() at time zone 'utc')::date $$;

-- The tier that applies now for a user: the paid tier while active, otherwise free.
create or replace function public.active_pass_tier(p_user uuid)
returns public.pass_tier
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select e.tier from public.entitlements e
     where e.user_id = p_user
       and e.tier <> 'free'
       and e.expires_at is not null
       and e.expires_at > now()
  ), 'free'::public.pass_tier);
$$;

create or replace function public.plans_this_month(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select c.count from public.usage_counters c
     where c.user_id = p_user and c.kind = 'plans_monthly' and c.period_start = public.utc_month_start()
  ), 0);
$$;

-- ---------------------------------------------------------------------------
-- What the app shows: the caller's pass and what is left this month.
-- ---------------------------------------------------------------------------
create or replace function public.plan_allowance()
returns table (
  tier public.pass_tier, plans_used integer, monthly_limit integer, remaining integer,
  can_generate boolean, reason text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := auth.uid();
  v_tier  public.pass_tier;
  v_used  integer;
  v_limit integer;
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  v_tier  := public.active_pass_tier(v_uid);
  v_used  := public.plans_this_month(v_uid);
  v_limit := public.monthly_plan_limit(v_tier);
  return query select
    v_tier,
    v_used,
    v_limit,
    case when v_limit is null then null::integer else greatest(v_limit - v_used, 0) end,
    (v_limit is null or (v_tier <> 'free' and v_used < v_limit)),
    case
      when v_tier = 'free' then 'no_pass'
      when v_limit is not null and v_used >= v_limit then 'monthly_limit'
      else null::text
    end;
end;
$$;

-- ---------------------------------------------------------------------------
-- BEFORE INSERT on plans: refuse without an active pass or over the month's cap,
-- otherwise count the plan in this UTC month.
-- ---------------------------------------------------------------------------
create or replace function public.enforce_plan_allowance()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_tier  public.pass_tier;
  v_used  integer;
  v_limit integer;
  v_month date := public.utc_month_start();
begin
  -- serialise concurrent inserts for the same user
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 42));

  v_tier  := public.active_pass_tier(new.user_id);
  v_used  := public.plans_this_month(new.user_id);
  v_limit := public.monthly_plan_limit(v_tier);

  if v_tier = 'free' then
    raise exception 'plan_locked:no_pass'
      using errcode = 'P0402', hint = 'A Starter or Unlimited pass writes plans.';
  end if;
  if v_limit is not null and v_used >= v_limit then
    raise exception 'plan_locked:monthly_limit'
      using errcode = 'P0402', hint = 'This month''s Starter plans are used.';
  end if;

  insert into public.usage_counters as u (user_id, kind, period_start, count)
  values (new.user_id, 'plans_monthly', v_month, 1)
  on conflict (user_id, kind, period_start)
  do update set count = u.count + 1, updated_at = now();

  return new;
end;
$$;
create trigger plans_enforce_allowance before insert on public.plans
  for each row execute function public.enforce_plan_allowance();

-- ---------------------------------------------------------------------------
-- Privileges: helpers are internal; only plan_allowance() is callable by users.
-- ---------------------------------------------------------------------------
revoke all on function public.enforce_plan_allowance() from public, anon, authenticated;
revoke all on function public.active_pass_tier(uuid) from public, anon, authenticated;
revoke all on function public.plans_this_month(uuid) from public, anon, authenticated;
revoke all on function public.plan_allowance() from public, anon;
grant execute on function public.plan_allowance() to authenticated;

commit;
