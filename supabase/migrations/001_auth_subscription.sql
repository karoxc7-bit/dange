-- =============================================================================
-- Dengsazi / Dang — Auth + Subscription (production)
-- Run in Supabase SQL Editor (or via CLI). Uses auth.users; never stores passwords.
-- =============================================================================

create extension if not exists "pgcrypto";

-- ---------- Enums (text + check = easy to extend) ----------
-- subscription_plan: annual | monthly | lifetime | trial | ...
-- subscription_status: active | expired | suspended | cancelled
-- account_status on profile mirrors access control beyond billing

-- ---------- Profiles (1:1 with auth.users) ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  full_name text not null default '',
  subscription_plan text not null default 'annual'
    check (subscription_plan in ('annual', 'monthly', 'lifetime', 'trial')),
  subscription_status text not null default 'active'
    check (subscription_status in ('active', 'expired', 'suspended', 'cancelled')),
  subscription_expires_at timestamptz,
  account_status text not null default 'active'
    check (account_status in ('active', 'suspended', 'disabled')),
  max_devices int not null default 2 check (max_devices between 1 and 20),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_login_at timestamptz
);

create index if not exists profiles_expires_idx
  on public.profiles (subscription_expires_at);
create index if not exists profiles_status_idx
  on public.profiles (subscription_status, account_status);

-- ---------- Subscription history (future payments / renewals) ----------
create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  plan text not null
    check (plan in ('annual', 'monthly', 'lifetime', 'trial')),
  status text not null
    check (status in ('active', 'expired', 'suspended', 'cancelled')),
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  notes text,
  created_by text default 'admin',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists subscriptions_user_idx
  on public.subscriptions (user_id, created_at desc);

-- ---------- Devices / sessions (device limit + revoke) ----------
create table if not exists public.user_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  device_key text not null,
  device_name text,
  platform text,
  last_seen_at timestamptz not null default now(),
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  unique (user_id, device_key)
);

create index if not exists user_devices_user_idx
  on public.user_devices (user_id);

-- ---------- updated_at helper ----------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists subscriptions_set_updated_at on public.subscriptions;
create trigger subscriptions_set_updated_at
  before update on public.subscriptions
  for each row execute function public.set_updated_at();

-- ---------- Auto-create profile when Admin creates Auth user ----------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data->>'full_name', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Effective entitlement (server truth) ----------
create or replace function public.effective_access_status(p public.profiles)
returns text
language sql
immutable
as $$
  select case
    when p.account_status in ('suspended', 'disabled') then 'suspended'
    when p.subscription_status = 'suspended' then 'suspended'
    when p.subscription_plan = 'lifetime'
      and p.subscription_status = 'active'
      and p.account_status = 'active' then 'active'
    when p.subscription_expires_at is not null
      and p.subscription_expires_at < now() then 'expired'
    when p.subscription_status = 'expired' then 'expired'
    when p.subscription_status = 'active'
      and p.account_status = 'active' then 'active'
    else coalesce(p.subscription_status, 'expired')
  end;
$$;

-- Client-facing RPC: profile + effective status + touch last_login
create or replace function public.get_my_profile()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  row public.profiles;
  eff text;
begin
  if uid is null then
    raise exception 'not authenticated';
  end if;

  update public.profiles
  set last_login_at = now()
  where id = uid;

  select * into row from public.profiles where id = uid;
  if not found then
    raise exception 'profile not found';
  end if;

  eff := public.effective_access_status(row);

  -- Keep subscription_status in sync when date passed (idempotent)
  if eff = 'expired' and row.subscription_status = 'active' then
    update public.profiles
    set subscription_status = 'expired'
    where id = uid;
    row.subscription_status := 'expired';
  end if;

  return jsonb_build_object(
    'id', row.id,
    'email', row.email,
    'full_name', row.full_name,
    'subscription_plan', row.subscription_plan,
    'subscription_status', row.subscription_status,
    'subscription_expires_at', row.subscription_expires_at,
    'account_status', row.account_status,
    'max_devices', row.max_devices,
    'created_at', row.created_at,
    'updated_at', row.updated_at,
    'last_login_at', row.last_login_at,
    'effective_status', eff
  );
end;
$$;

revoke all on function public.get_my_profile() from public;
grant execute on function public.get_my_profile() to authenticated;

-- Register / refresh device; enforce max_devices for new keys
create or replace function public.register_device(
  p_device_key text,
  p_device_name text default null,
  p_platform text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  prof public.profiles;
  existing uuid;
  active_count int;
  eff text;
begin
  if uid is null then
    raise exception 'not authenticated';
  end if;
  if p_device_key is null or length(trim(p_device_key)) < 8 then
    raise exception 'invalid device key';
  end if;

  select * into prof from public.profiles where id = uid;
  if not found then
    raise exception 'profile not found';
  end if;

  eff := public.effective_access_status(prof);
  if eff = 'suspended' then
    raise exception 'account suspended';
  end if;

  select id into existing
  from public.user_devices
  where user_id = uid and device_key = p_device_key;

  if existing is not null then
    update public.user_devices
    set
      last_seen_at = now(),
      device_name = coalesce(p_device_name, device_name),
      platform = coalesce(p_platform, platform),
      revoked_at = null
    where id = existing and revoked_at is null;

    if not found then
      -- was revoked
      raise exception 'device revoked';
    end if;

    return jsonb_build_object('ok', true, 'device_id', existing);
  end if;

  select count(*) into active_count
  from public.user_devices
  where user_id = uid and revoked_at is null;

  if active_count >= prof.max_devices then
    raise exception 'device limit reached';
  end if;

  insert into public.user_devices (user_id, device_key, device_name, platform)
  values (uid, p_device_key, p_device_name, p_platform)
  returning id into existing;

  return jsonb_build_object('ok', true, 'device_id', existing);
end;
$$;

revoke all on function public.register_device(text, text, text) from public;
grant execute on function public.register_device(text, text, text) to authenticated;

-- ---------- RLS ----------
alter table public.profiles enable row level security;
alter table public.subscriptions enable row level security;
alter table public.user_devices enable row level security;

-- Profiles: read own only. No client writes (Admin uses Dashboard / service role).
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles for select
  to authenticated
  using (auth.uid() = id);

-- Block insert/update/delete from anon/authenticated (service role bypasses RLS)
drop policy if exists "profiles_no_client_write" on public.profiles;

-- Subscriptions: read own history only
drop policy if exists "subscriptions_select_own" on public.subscriptions;
create policy "subscriptions_select_own"
  on public.subscriptions for select
  to authenticated
  using (auth.uid() = user_id);

-- Devices: read own; writes go through register_device RPC
drop policy if exists "devices_select_own" on public.user_devices;
create policy "devices_select_own"
  on public.user_devices for select
  to authenticated
  using (auth.uid() = user_id);

-- ---------- Admin helper view (service role / SQL editor) ----------
comment on table public.profiles is
  'App user profile + current entitlement. Create Auth user in Dashboard, then UPDATE this row (plan/expiry).';

comment on column public.profiles.subscription_expires_at is
  'NULL only meaningful for lifetime; annual/monthly must have a date.';
