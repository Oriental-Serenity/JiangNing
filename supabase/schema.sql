-- ============================================================
-- ApexFast Supabase 建表脚本
-- 在 Supabase SQL Editor 中执行
-- ============================================================

-- 1. 用户资料表
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text,
  avatar_url text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- 2. 待办任务表
create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  completed boolean default false,
  completed_at timestamptz,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  deleted boolean default false
);

create index if not exists tasks_user_id_idx on public.tasks(user_id);
create index if not exists tasks_created_at_idx on public.tasks(created_at desc);

-- 3. 用户设置表
create table if not exists public.settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  theme_mode text default 'light',
  language text default 'zh-CN',
  auto_save boolean default true,
  startup_page text default 'recent',
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- 4. 全量数据快照表（登录后导入 / 30 分钟自动同步 / 云端恢复）
create table if not exists public.user_data (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

alter table public.user_data add column if not exists revision bigint not null default 0;
alter table public.user_data add column if not exists checksum text not null default '';
alter table public.user_data add column if not exists format_version integer not null default 1;

-- 云端只保留 user_data 中每个用户的一份最新快照。
drop table if exists public.user_backups;

-- ============================================================
-- Row Level Security
-- ============================================================
alter table public.profiles enable row level security;
alter table public.tasks enable row level security;
alter table public.settings enable row level security;
alter table public.user_data enable row level security;

-- 多设备同步通知（重复执行安全）
do $$
begin
  alter publication supabase_realtime add table public.user_data;
exception
  when duplicate_object then null;
end $$;

-- profiles：用户只能读写自己的资料
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated with check ((select auth.uid()) = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- tasks：用户只能读写自己的任务
drop policy if exists "tasks_select_own" on public.tasks;
create policy "tasks_select_own" on public.tasks
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "tasks_insert_own" on public.tasks;
create policy "tasks_insert_own" on public.tasks
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists "tasks_update_own" on public.tasks;
create policy "tasks_update_own" on public.tasks
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "tasks_delete_own" on public.tasks;
create policy "tasks_delete_own" on public.tasks
  for delete to authenticated using ((select auth.uid()) = user_id);

-- settings：用户只能读写自己的设置
drop policy if exists "settings_select_own" on public.settings;
create policy "settings_select_own" on public.settings
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "settings_insert_own" on public.settings;
create policy "settings_insert_own" on public.settings
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists "settings_update_own" on public.settings;
create policy "settings_update_own" on public.settings
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- user_data：用户只能读写自己的数据快照
drop policy if exists "user_data_select_own" on public.user_data;
create policy "user_data_select_own" on public.user_data
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "user_data_insert_own" on public.user_data;
create policy "user_data_insert_own" on public.user_data
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists "user_data_update_own" on public.user_data;
create policy "user_data_update_own" on public.user_data
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- 在同一事务内校验 revision、写入当前快照，避免多设备静默覆盖。
create or replace function public.commit_user_backup(
  expected_revision bigint,
  snapshot jsonb,
  snapshot_checksum text,
  snapshot_format_version integer default 1
)
returns table(committed boolean, revision bigint)
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  current_revision bigint;
  next_revision bigint;
begin
  if caller_id is null then
    raise exception 'authentication required';
  end if;
  if snapshot is null or snapshot_checksum is null or snapshot_checksum = '' then
    raise exception 'invalid backup payload';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(caller_id::text, 0)
  );
  select ud.revision into current_revision
    from public.user_data ud where ud.user_id = caller_id for update;
  current_revision := coalesce(current_revision, 0);

  if current_revision <> expected_revision then
    return query select false, current_revision;
    return;
  end if;

  next_revision := current_revision + 1;
  insert into public.user_data (
    user_id, data, revision, checksum, format_version, created_at, updated_at
  ) values (
    caller_id, snapshot, next_revision, snapshot_checksum,
    snapshot_format_version, now(), now()
  )
  on conflict (user_id) do update set
    data = excluded.data,
    revision = excluded.revision,
    checksum = excluded.checksum,
    format_version = excluded.format_version,
    updated_at = excluded.updated_at;

  return query select true, next_revision;
end;
$$;

revoke all on function public.commit_user_backup(bigint, jsonb, text, integer)
  from public, anon;
grant execute on function public.commit_user_backup(bigint, jsonb, text, integer)
  to authenticated;

-- 当前快照只能经原子函数写入。
revoke insert, update, delete on public.user_data from authenticated;
grant select on public.user_data to authenticated;

-- ============================================================
-- 触发器：新用户注册时自动创建 profiles 和 settings
-- ============================================================
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, username)
  values (new.id, coalesce(new.raw_user_meta_data->>'username', split_part(new.email, '@', 1)));

  insert into public.settings (user_id)
  values (new.id);

  return new;
end;
$$;

revoke execute on function private.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

drop function if exists public.handle_new_user();
