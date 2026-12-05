-- ============================================================
-- ApexFast 增量多设备同步（取代整包快照）
-- 在 Supabase SQL Editor 中执行（可重复执行）
-- ============================================================

-- 1. 增量实体表：每个用户每种实体(任务/分组/笔记/分组)一行，主键 (user_id, entity_type, sync_id)
create table if not exists public.entity_records (
  user_id uuid not null references auth.users(id) on delete cascade,
  entity_type text not null,          -- 'task' | 'taskGroup' | 'note' | 'noteGroup'
  sync_id text not null,              -- 实体的 syncId（uuid）
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (user_id, entity_type, sync_id)
);

-- 拉取水线按 updated_at 过滤，需要索引
create index if not exists entity_records_user_updated_idx
  on public.entity_records(user_id, updated_at);

alter table public.entity_records enable row level security;

-- 客户端只能读取自己的实体；写入一律走 push_entities RPC
drop policy if exists "entity_records_select_own" on public.entity_records;
create policy "entity_records_select_own" on public.entity_records
  for select to authenticated using ((select auth.uid()) = user_id);

revoke all on public.entity_records from public, anon;
grant select on public.entity_records to authenticated;

-- 2. 推送 RPC：批量 upsert，服务器盖 updated_at = now()，返回服务器当前时间作水线
create or replace function public.push_entities(changes jsonb)
returns table(server_now timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller_id uuid := auth.uid();
  ch jsonb;
begin
  if caller_id is null then
    raise exception 'authentication required';
  end if;
  if changes is null or jsonb_typeof(changes) <> 'array' then
    raise exception 'invalid changes payload';
  end if;

  for ch in select jsonb_array_elements(changes) loop
    insert into public.entity_records (
      user_id, entity_type, sync_id, payload, updated_at
    ) values (
      caller_id,
      ch->>'entity_type',
      ch->>'sync_id',
      coalesce(ch->'payload', '{}'::jsonb),
      now()
    )
    on conflict (user_id, entity_type, sync_id) do update set
      payload = excluded.payload,
      updated_at = excluded.updated_at;
  end loop;

  return query select now();
end;
$$;

revoke all on function public.push_entities(jsonb) from public, anon;
grant execute on function public.push_entities(jsonb) to authenticated;

-- 3. 多设备实时通知：其它设备写入后触发本端拉取
do $$
begin
  alter publication supabase_realtime add table public.entity_records;
exception
  when duplicate_object then null;
end $$;

-- 说明：旧的整包快照表 public.user_data 与 commit_user_backup 不再使用，
-- 保留但不读写；确认无误后可另行 drop。
