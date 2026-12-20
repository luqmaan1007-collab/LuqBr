-- LuqBr hosted multiplayer rooms (Supabase Postgres + Realtime)
-- Run this in Supabase SQL Editor. Enable Anonymous Sign-Ins in Auth settings first.

create extension if not exists pgcrypto;

create table if not exists public.game_rooms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  created_by uuid not null references auth.users(id) on delete cascade,
  status text not null default 'waiting' check (status in ('waiting','active','finished')),
  game_type text not null default 'chess',
  state jsonb not null default '{}'::jsonb,
  version bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.game_room_players (
  room_id uuid not null references public.game_rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  color text not null check (color in ('white','black')),
  joined_at timestamptz not null default now(),
  primary key (room_id, user_id),
  unique (room_id, color)
);

create table if not exists public.game_moves (
  room_id uuid not null references public.game_rooms(id) on delete cascade,
  version bigint not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  move jsonb not null,
  created_at timestamptz not null default now(),
  primary key (room_id, version)
);

create or replace function public.is_game_room_member(p_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $fn$
  select exists (select 1 from public.game_room_players where room_id = p_room_id and user_id = auth.uid());
$fn$;

alter table public.game_rooms enable row level security;
alter table public.game_room_players enable row level security;
alter table public.game_moves enable row level security;

drop policy if exists "room members can read rooms" on public.game_rooms;
create policy "room members can read rooms" on public.game_rooms for select to authenticated using (public.is_game_room_member(id));
drop policy if exists "players can read room members" on public.game_room_players;
create policy "players can read room members" on public.game_room_players for select to authenticated using (public.is_game_room_member(room_id));
drop policy if exists "players can read moves" on public.game_moves;
create policy "players can read moves" on public.game_moves for select to authenticated using (public.is_game_room_member(room_id));

do $fn$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'game_rooms') then
    alter publication supabase_realtime add table public.game_rooms;
  end if;
end
$fn$;

create or replace function public.create_game_room(p_game_type text default 'chess')
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_room public.game_rooms;
  v_color text;
  v_code text;
begin
  if v_user is null then raise exception 'Sign in is required'; end if;
  if p_game_type not in ('chess') then raise exception 'Unsupported game type'; end if;
  v_color := case when random() < 0.5 then 'white' else 'black' end;
  loop
    v_code := upper(substr(encode(gen_random_bytes(5), 'hex'), 1, 8));
    exit when not exists (select 1 from public.game_rooms where code = v_code);
  end loop;
  insert into public.game_rooms(code, created_by, game_type)
  values (v_code, v_user, p_game_type) returning * into v_room;
  insert into public.game_room_players(room_id, user_id, color)
  values (v_room.id, v_user, v_color);
  return jsonb_build_object('room_id', v_room.id, 'code', v_room.code, 'color', v_color, 'status', v_room.status, 'version', v_room.version);
end;
$$;

create or replace function public.join_game_room(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_room public.game_rooms;
  v_color text;
begin
  if v_user is null then raise exception 'Sign in is required'; end if;
  select * into v_room from public.game_rooms where code = upper(trim(p_code)) for update;
  if not found then raise exception 'Room not found'; end if;
  if exists (select 1 from public.game_room_players where room_id = v_room.id and user_id = v_user) then
    select color into v_color from public.game_room_players where room_id = v_room.id and user_id = v_user;
    return jsonb_build_object('room_id', v_room.id, 'code', v_room.code, 'color', v_color, 'status', v_room.status, 'version', v_room.version);
  end if;
  if v_room.status <> 'waiting' then raise exception 'Room is not waiting for another player'; end if;
  if (select count(*) from public.game_room_players where room_id = v_room.id) >= 2 then raise exception 'Room is full'; end if;
  select case when color = 'white' then 'black' else 'white' end into v_color
    from public.game_room_players where room_id = v_room.id limit 1;
  insert into public.game_room_players(room_id, user_id, color) values (v_room.id, v_user, v_color);
  update public.game_rooms set status = 'active', updated_at = now() where id = v_room.id returning * into v_room;
  return jsonb_build_object('room_id', v_room.id, 'code', v_room.code, 'color', v_color, 'status', v_room.status, 'version', v_room.version);
end;
$$;

create or replace function public.submit_game_move(
  p_room_id uuid,
  p_expected_version bigint,
  p_move jsonb,
  p_next_state jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_room public.game_rooms;
  v_color text;
  v_new_version bigint;
begin
  if v_user is null then raise exception 'Sign in is required'; end if;
  select * into v_room from public.game_rooms where id = p_room_id for update;
  if not found or v_room.status <> 'active' then raise exception 'Game is not active'; end if;
  select color into v_color from public.game_room_players where room_id = p_room_id and user_id = v_user;
  if v_color is null then raise exception 'You are not a player in this room'; end if;
  if v_room.version <> p_expected_version then raise exception 'Game state is out of date; refresh the room'; end if;
  if coalesce(v_room.state->>'turn', 'white') <> v_color then raise exception 'It is not your turn'; end if;
  v_new_version := v_room.version + 1;
  update public.game_rooms
    set state = p_next_state, version = v_new_version, updated_at = now()
    where id = p_room_id;
  insert into public.game_moves(room_id, version, user_id, move)
    values (p_room_id, v_new_version, v_user, p_move);
  return jsonb_build_object('ok', true, 'version', v_new_version);
end;
$$;

revoke all on function public.create_game_room(text) from public;
revoke all on function public.join_game_room(text) from public;
revoke all on function public.submit_game_move(uuid,bigint,jsonb,jsonb) from public;
grant execute on function public.create_game_room(text) to authenticated;
grant execute on function public.join_game_room(text) to authenticated;
grant execute on function public.submit_game_move(uuid,bigint,jsonb,jsonb) to authenticated;

grant select on public.game_rooms, public.game_room_players, public.game_moves to authenticated;


-- Consent-gated live chess broadcasts.
-- A room is discoverable only while it is active and BOTH players have opted in.
create table if not exists public.game_room_broadcast_consents (
  room_id uuid not null references public.game_rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  consented_at timestamptz not null default now(),
  primary key (room_id, user_id)
);

alter table public.game_room_broadcast_consents enable row level security;

drop policy if exists "players can read their own broadcast consent" on public.game_room_broadcast_consents;
create policy "players can read their own broadcast consent"
  on public.game_room_broadcast_consents for select to authenticated
  using (user_id = auth.uid() and public.is_game_room_member(room_id));

drop policy if exists "players can add their own broadcast consent" on public.game_room_broadcast_consents;
create policy "players can add their own broadcast consent"
  on public.game_room_broadcast_consents for insert to authenticated
  with check (user_id = auth.uid() and public.is_game_room_member(room_id));

drop policy if exists "players can remove their own broadcast consent" on public.game_room_broadcast_consents;
create policy "players can remove their own broadcast consent"
  on public.game_room_broadcast_consents for delete to authenticated
  using (user_id = auth.uid() and public.is_game_room_member(room_id));

grant select, insert, delete on public.game_room_broadcast_consents to authenticated;

create or replace function public.is_game_room_broadcast_public(p_room_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $fn$
  select exists (
    select 1
    from public.game_rooms r
    where r.id = p_room_id
      and r.status = 'active'
      and r.game_type = 'chess'
      and (select count(*) from public.game_room_players p where p.room_id = r.id) = 2
      and (select count(*) from public.game_room_broadcast_consents c where c.room_id = r.id) = 2
  );
$fn$;

revoke all on function public.is_game_room_broadcast_public(uuid) from public;
grant execute on function public.is_game_room_broadcast_public(uuid) to authenticated;

-- Add a second permissive SELECT policy: private rooms remain player-only,
-- while fully consented active games become readable by authenticated spectators.
drop policy if exists "consented active broadcasts are readable" on public.game_rooms;
create policy "consented active broadcasts are readable"
  on public.game_rooms for select to authenticated
  using (public.is_game_room_broadcast_public(id));

create or replace function public.set_game_broadcast_consent(
  p_room_id uuid,
  p_enabled boolean
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_user uuid := auth.uid();
  v_room public.game_rooms;
  v_consents integer;
begin
  if v_user is null then raise exception 'Sign in is required'; end if;

  select * into v_room
  from public.game_rooms
  where id = p_room_id
  for update;

  if not found or v_room.status <> 'active' or v_room.game_type <> 'chess' then
    raise exception 'Only an active chess game can be broadcast';
  end if;

  if not exists (
    select 1 from public.game_room_players
    where room_id = p_room_id and user_id = v_user
  ) then
    raise exception 'Only a player in this game can change broadcast consent';
  end if;

  if p_enabled then
    insert into public.game_room_broadcast_consents(room_id, user_id)
    values (p_room_id, v_user)
    on conflict (room_id, user_id) do update
      set consented_at = now();
  else
    delete from public.game_room_broadcast_consents
    where room_id = p_room_id and user_id = v_user;
  end if;

  select count(*) into v_consents
  from public.game_room_broadcast_consents
  where room_id = p_room_id;

  -- Touch the room so Realtime subscribers refresh the public feed immediately.
  update public.game_rooms set updated_at = now() where id = p_room_id;

  return jsonb_build_object(
    'room_id', p_room_id,
    'your_consent', p_enabled,
    'consenting_players', v_consents,
    'broadcast_enabled', v_consents = 2 and v_room.status = 'active'
  );
end;
$fn$;

create or replace function public.list_live_broadcasts(p_search text default null)
returns jsonb
language sql
stable
security definer
set search_path = public
as $fn$
  with eligible as (
    select
      r.id,
      r.game_type,
      r.state,
      r.version,
      r.updated_at,
      wp.user_id as white_id,
      bp.user_id as black_id,
      coalesce(
        nullif(wu.raw_user_meta_data->>'username', ''),
        nullif(wu.raw_user_meta_data->>'display_name', ''),
        nullif(wu.raw_user_meta_data->>'full_name', ''),
        nullif(wu.raw_user_meta_data->>'name', ''),
        'Player-' || left(wp.user_id::text, 8)
      ) as white_name,
      coalesce(
        nullif(bu.raw_user_meta_data->>'username', ''),
        nullif(bu.raw_user_meta_data->>'display_name', ''),
        nullif(bu.raw_user_meta_data->>'full_name', ''),
        nullif(bu.raw_user_meta_data->>'name', ''),
        'Player-' || left(bp.user_id::text, 8)
      ) as black_name,
      case when coalesce(wu.raw_user_meta_data->>'rating', '') ~ '^[0-9]+(\.[0-9]+)?$'
        then (wu.raw_user_meta_data->>'rating')::numeric else null end as white_rating,
      case when coalesce(bu.raw_user_meta_data->>'rating', '') ~ '^[0-9]+(\.[0-9]+)?$'
        then (bu.raw_user_meta_data->>'rating')::numeric else null end as black_rating
    from public.game_rooms r
    join public.game_room_players wp on wp.room_id = r.id and wp.color = 'white'
    join auth.users wu on wu.id = wp.user_id
    join public.game_room_players bp on bp.room_id = r.id and bp.color = 'black'
    join auth.users bu on bu.id = bp.user_id
    where r.status = 'active'
      and r.game_type = 'chess'
      and (select count(*) from public.game_room_players p where p.room_id = r.id) = 2
      and (select count(*) from public.game_room_broadcast_consents c where c.room_id = r.id) = 2
  )
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'game_id', e.id,
        'game_type', e.game_type,
        'white', jsonb_build_object('user_id', e.white_id, 'username', e.white_name, 'rating', e.white_rating),
        'black', jsonb_build_object('user_id', e.black_id, 'username', e.black_name, 'rating', e.black_rating),
        'state', e.state,
        'version', e.version,
        'updated_at', e.updated_at,
        'broadcast_enabled', true
      ) order by e.updated_at desc
    ),
    '[]'::jsonb
  )
  from eligible e
  where nullif(trim(coalesce(p_search, '')), '') is null
     or e.white_name ilike '%' || trim(p_search) || '%'
     or e.black_name ilike '%' || trim(p_search) || '%';
$fn$;

revoke all on function public.set_game_broadcast_consent(uuid, boolean) from public;
revoke all on function public.list_live_broadcasts(text) from public;
grant execute on function public.set_game_broadcast_consent(uuid, boolean) to authenticated;
grant execute on function public.list_live_broadcasts(text) to authenticated;
