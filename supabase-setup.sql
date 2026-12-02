-- =====================================================================
-- 意符文化办公室 3D · 多人实时协作一键初始化脚本（Supabase SQL Editor）
-- 使用方式：打开 Supabase 控制台 → SQL Editor → New query → 粘贴全部内容 → Run
-- 注意：把下面第 14 行的默认口令 'yifu2026' 改成你自己的团队编辑口令
-- =====================================================================

-- 1. 团队编辑口令表（开启 RLS 且不开放任何公开读取权限，前端无法窃取口令）
create table if not exists public.office_secrets (
  room text primary key,
  edit_pass text not null
);
alter table public.office_secrets enable row level security;

-- 设置默认房间的编辑口令（★ 请按需修改 'yifu2026'）
insert into public.office_secrets (room, edit_pass)
values ('yifu-18f', 'yifu2026')
on conflict (room) do update set edit_pass = excluded.edit_pass;

-- 2. 家具位置与工位信息表（按物体粒度存储，多人同时改不同工位互不覆盖）
create table if not exists public.office_items (
  room text not null,
  item_id text not null,
  pos jsonb,
  info jsonb,
  updated_by text,
  updated_at timestamptz not null default now(),
  primary key (room, item_id)
);
alter table public.office_items enable row level security;

drop policy if exists "public read office_items" on public.office_items;
create policy "public read office_items"
  on public.office_items for select
  using (true);

-- 3. 多媒体画板表（每块画板独立一行）
create table if not exists public.office_boards (
  room text not null,
  board_id text not null,
  data jsonb not null,
  updated_by text,
  updated_at timestamptz not null default now(),
  primary key (room, board_id)
);
alter table public.office_boards enable row level security;

drop policy if exists "public read office_boards" on public.office_boards;
create policy "public read office_boards"
  on public.office_boards for select
  using (true);

-- 4. 口令校验与安全写入 RPC（所有写入都在服务端校验口令）
create or replace function public.office_verify_pass(p_room text, p_pass text)
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists(
    select 1 from public.office_secrets
    where room = p_room and edit_pass = p_pass
  );
$$;

create or replace function public.office_upsert_item(
  p_room text,
  p_pass text,
  p_item_id text,
  p_pos jsonb default null,
  p_info jsonb default null,
  p_actor text default ''
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.office_verify_pass(p_room, p_pass) then
    raise exception 'invalid_passcode';
  end if;
  insert into public.office_items (room, item_id, pos, info, updated_by, updated_at)
  values (p_room, p_item_id, p_pos, p_info, p_actor, now())
  on conflict (room, item_id) do update set
    pos = coalesce(excluded.pos, office_items.pos),
    info = coalesce(excluded.info, office_items.info),
    updated_by = excluded.updated_by,
    updated_at = now();
  return true;
end;
$$;

create or replace function public.office_upsert_board(
  p_room text,
  p_pass text,
  p_board_id text,
  p_data jsonb,
  p_actor text default ''
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.office_verify_pass(p_room, p_pass) then
    raise exception 'invalid_passcode';
  end if;
  insert into public.office_boards (room, board_id, data, updated_by, updated_at)
  values (p_room, p_board_id, p_data, p_actor, now())
  on conflict (room, board_id) do update set
    data = excluded.data,
    updated_by = excluded.updated_by,
    updated_at = now();
  return true;
end;
$$;

create or replace function public.office_delete_board(
  p_room text,
  p_pass text,
  p_board_id text
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.office_verify_pass(p_room, p_pass) then
    raise exception 'invalid_passcode';
  end if;
  delete from public.office_boards where room = p_room and board_id = p_board_id;
  return true;
end;
$$;

create or replace function public.office_replace_layout(
  p_room text,
  p_pass text,
  p_pos jsonb,
  p_info jsonb,
  p_boards jsonb,
  p_actor text default ''
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  k text;
  b jsonb;
begin
  if not public.office_verify_pass(p_room, p_pass) then
    raise exception 'invalid_passcode';
  end if;

  delete from public.office_items where room = p_room;
  for k in
    select distinct key from (
      select jsonb_object_keys(coalesce(p_pos, '{}'::jsonb)) as key
      union
      select jsonb_object_keys(coalesce(p_info, '{}'::jsonb)) as key
    ) t
  loop
    insert into public.office_items (room, item_id, pos, info, updated_by, updated_at)
    values (p_room, k, p_pos -> k, p_info -> k, p_actor, now());
  end loop;

  delete from public.office_boards where room = p_room;
  for b in select * from jsonb_array_elements(coalesce(p_boards, '[]'::jsonb))
  loop
    insert into public.office_boards (room, board_id, data, updated_by, updated_at)
    values (p_room, b ->> 'id', b, p_actor, now());
  end loop;

  return true;
end;
$$;

create or replace function public.office_reset_positions(p_room text, p_pass text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.office_verify_pass(p_room, p_pass) then
    raise exception 'invalid_passcode';
  end if;
  update public.office_items set pos = null, updated_at = now() where room = p_room;
  delete from public.office_items where room = p_room and pos is null and info is null;
  return true;
end;
$$;

grant execute on function public.office_verify_pass(text, text) to anon, authenticated;
grant execute on function public.office_upsert_item(text, text, text, jsonb, jsonb, text) to anon, authenticated;
grant execute on function public.office_upsert_board(text, text, text, jsonb, text) to anon, authenticated;
grant execute on function public.office_delete_board(text, text, text) to anon, authenticated;
grant execute on function public.office_replace_layout(text, text, jsonb, jsonb, jsonb, text) to anon, authenticated;
grant execute on function public.office_reset_positions(text, text) to anon, authenticated;

-- 5. 画板媒体云存储桶（图片 / 视频 / GIF / PDF，单文件上限 50MB，公开可读）
insert into storage.buckets (id, name, public, file_size_limit)
values ('office-media', 'office-media', true, 52428800)
on conflict (id) do update set public = true, file_size_limit = 52428800;

drop policy if exists "public read office-media" on storage.objects;
create policy "public read office-media"
  on storage.objects for select
  using (bucket_id = 'office-media');

drop policy if exists "public upload office-media" on storage.objects;
create policy "public upload office-media"
  on storage.objects for insert
  with check (bucket_id = 'office-media');
