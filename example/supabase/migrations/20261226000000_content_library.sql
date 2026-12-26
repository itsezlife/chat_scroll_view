-- The content library: packs of stickers and custom emoji, what each piece
-- of content is, the packs each user has, the files in Storage; and the
-- reactions there are, the same for every chat.
--
-- Content is named by the client's content key as it encodes it, the text a
-- reaction is too (see the message reactions migration): "document:<id>",
-- "unicode:1F44D". The server compares keys and reads nothing else from them.
--
-- A file is an object of the private bucket `library`. An item names its path
-- there; the client asks for the path (get_content_file) and then reads the
-- object by range as the signed-in user. The functions and the bucket's
-- policy let the same users in, so a file refused is never taken for one
-- there is not.
--
-- Nothing here is written by a client: packs, content and reactions are
-- seeded (seeds/content_library.sql), a user's packs are given when the user
-- is made.
--
-- Errors: a limit or a cursor out of range is SQLSTATE 22023, a caller with
-- no user 28000 (require_user_id).

-- --- Packs and content -------------------------------------------------------

create table if not exists public.content_packs (
  id text collate "C" primary key check (char_length(id) between 1 and 256),
  kind text not null check (kind in ('stickers', 'masks', 'emoji')),
  title text not null,
  -- The key of the content that stands for the pack; null for its first.
  cover text,
  -- Whether the platform itself publishes it.
  official boolean not null default false,
  -- Its place among the packs every new user is given; null for one nobody
  -- is given.
  default_rank int4 check (default_rank is null or default_rank >= 0)
);

create table if not exists public.content_items (
  key text collate "C" primary key check (char_length(key) between 1 and 256),
  -- The pack it was published in and its place there; no pack for content sent
  -- on its own, or whose pack is gone.
  pack_id text collate "C" references public.content_packs (id) on delete set null,
  pack_position int4 check (pack_position is null or pack_position >= 0),
  semantic_kind text not null check (semantic_kind in (
    'unicode_emoji', 'custom_emoji', 'sticker', 'mask', 'gif'
  )),
  media_form text not null check (media_form in (
    'glyph', 'still', 'vector_animation', 'vector_image', 'animated_image', 'video'
  )),
  animated boolean not null default false,
  -- Whether it takes the colour of the text around it.
  tintable boolean not null default false,
  -- Whether using it is gated.
  locked boolean not null default false,
  -- Whether it plays while it downloads.
  streamable boolean not null default false,
  width int4 check (width > 0),
  height int4 check (height > 0),
  byte_size int8 check (byte_size >= 0),
  duration_ms int8 check (duration_ms >= 0),
  -- What is drawn before the file is there: { "raster": base64 } or
  -- { "outline": SVG path data, "width", "height" }.
  preview jsonb check (preview is null or jsonb_typeof(preview) = 'object'),
  spoken_name text,
  shortcode text,
  file_name text,
  mime_type text,
  -- The emoji it stands for.
  emoji text,
  -- Its object in the bucket `library`; null for content without a file.
  storage_path text,
  check (pack_id is null or pack_position is not null),
  constraint content_items_pack_place unique (pack_id, pack_position)
    deferrable initially immediate
);

create index if not exists content_items_emoji_idx on public.content_items (emoji);

comment on table public.content_packs is
  'The packs there are; seeded, read by get_pack and get_installed_packs.';
comment on table public.content_items is
  'Every piece of content by its key: what it is, its pack and its place there, its file in Storage.';

-- --- The packs a user has ----------------------------------------------------

create table if not exists public.user_packs (
  user_id int4 not null references public.users (id) on delete cascade,
  pack_id text collate "C" not null references public.content_packs (id) on delete cascade,
  -- The place among the user's own, 0 first.
  position int4 not null check (position >= 0),
  primary key (user_id, pack_id),
  constraint user_packs_place unique (user_id, position)
    deferrable initially immediate
);

create index if not exists user_packs_pack_idx on public.user_packs (pack_id);

comment on table public.user_packs is
  'The packs each user has installed, in order; a new user is given the default ones.';

-- Gives [p_user_id], or everyone without one, the default packs they do not
-- have, after those they do.
create or replace function public.give_default_packs(p_user_id int4 default null)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.user_packs (user_id, pack_id, position)
  select
    u.id,
    p.id,
    coalesce((
      select max(o.position) + 1 from public.user_packs o where o.user_id = u.id
    ), 0) + row_number() over (partition by u.id order by p.default_rank, p.id) - 1
  from public.users u
  cross join public.content_packs p
  where (p_user_id is null or u.id = p_user_id)
    and p.default_rank is not null
    and not exists (
      select 1 from public.user_packs h
      where h.user_id = u.id and h.pack_id = p.id
    )
  on conflict (user_id, pack_id) do nothing;
$$;

create or replace function public.users_give_default_packs()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.give_default_packs(new.id);
  return null;
end;
$$;

drop trigger if exists users_give_default_packs on public.users;
create trigger users_give_default_packs
  after insert on public.users
  for each row
  execute function public.users_give_default_packs();

-- --- The reactions there are ---------------------------------------------------

create table if not exists public.available_reactions (
  reaction text primary key check (char_length(reaction) between 1 and 256),
  position int4 not null check (position >= 0),
  constraint available_reactions_place unique (position)
    deferrable initially immediate
);

comment on table public.available_reactions is
  'The reactions a client offers, in order. What a chat allows of them is chats.reactions_mode''s.';

-- --- Row level security ----------------------------------------------------------
-- A signed-in user reads the content and their own list; nobody writes either
-- through the API.

alter table public.content_packs enable row level security;
alter table public.content_items enable row level security;
alter table public.user_packs enable row level security;
alter table public.available_reactions enable row level security;

revoke all on public.content_packs from anon, authenticated;
revoke all on public.content_items from anon, authenticated;
revoke all on public.user_packs from anon, authenticated;
revoke all on public.available_reactions from anon, authenticated;

grant select on public.content_packs to authenticated;
grant select on public.content_items to authenticated;
grant select on public.user_packs to authenticated;
grant select on public.available_reactions to authenticated;

create policy content_packs_select on public.content_packs
  for select to authenticated
  using (true);

create policy content_items_select on public.content_items
  for select to authenticated
  using (true);

create policy user_packs_select_own on public.user_packs
  for select to authenticated
  using (user_id = (select public.current_user_id()));

create policy available_reactions_select on public.available_reactions
  for select to authenticated
  using (true);

-- --- The files --------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('library', 'library', false)
on conflict (id) do nothing;

create policy library_files_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'library'
    and (select public.current_user_id()) is not null
  );

-- --- What a client is told ---------------------------------------------------------

-- An item as every answer carries it.
create or replace function public.content_item_json(i public.content_items)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_build_object(
    'key', i.key,
    'semantic_kind', i.semantic_kind,
    'media_form', i.media_form,
    'animated', i.animated,
    'tintable', i.tintable,
    'locked', i.locked,
    'streamable', i.streamable,
    'width', i.width,
    'height', i.height,
    'byte_size', i.byte_size,
    'duration_ms', i.duration_ms,
    'preview', i.preview,
    'spoken_name', i.spoken_name,
    'shortcode', i.shortcode,
    'pack_id', i.pack_id,
    'file_name', i.file_name,
    'mime_type', i.mime_type,
    'emoji', i.emoji
  );
$$;

create or replace function public.check_page_limit(p_limit int4)
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_limit is null or p_limit not between 1 and 100 then
    raise exception 'limit must be 1 to 100' using errcode = '22023';
  end if;
end;
$$;

-- The place a page starts after, its cursor being the last one's place;
-- -1 without a cursor.
create or replace function public.place_of_cursor(p_cursor text)
returns int4
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_cursor is null then
    return -1;
  end if;
  if p_cursor !~ '^\d{1,9}$' then
    raise exception 'cursor is not a cursor' using errcode = '22023';
  end if;
  return p_cursor::int4;
end;
$$;

-- get_installed_packs — a page of the caller's packs, in their order:
-- { packs: [{ id, title }], next_cursor }, the cursor null on the last page.
create or replace function public.get_installed_packs(
  p_limit int4 default 50,
  p_cursor text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  after_it int4 := public.place_of_cursor(p_cursor);
begin
  perform public.check_page_limit(p_limit);
  return (
    with remaining as (
      select p.id, p.title, up.position,
        row_number() over (order by up.position) as place
      from public.user_packs up
      join public.content_packs p on p.id = up.pack_id
      where up.user_id = me and up.position > after_it
      order by up.position
      limit p_limit + 1
    )
    select jsonb_build_object(
      'packs', coalesce(
        jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title) order by r.place)
          filter (where r.place <= p_limit),
        '[]'::jsonb
      ),
      'next_cursor', case when count(*) > p_limit then
        (max(r.position) filter (where r.place = p_limit))::text
      end
    )
    from remaining r
  );
end;
$$;

-- get_pack — the pack with everything in it, whether the caller has it or
-- not: { id, kind, title, cover, official, items }; null when there is none.
create or replace function public.get_pack(p_pack_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_user_id();
  return (
    select jsonb_build_object(
      'id', p.id,
      'kind', p.kind,
      'title', p.title,
      'cover', p.cover,
      'official', p.official,
      'items', coalesce((
        select jsonb_agg(public.content_item_json(i) order by i.pack_position)
        from public.content_items i
        where i.pack_id = p.id
      ), '[]'::jsonb)
    )
    from public.content_packs p
    where p.id = p_pack_id
  );
end;
$$;

-- get_pack_contents — a page of what the pack holds, in its order:
-- { items, next_cursor }; nothing for a pack there is not.
create or replace function public.get_pack_contents(
  p_pack_id text,
  p_limit int4 default 50,
  p_cursor text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  after_it int4 := public.place_of_cursor(p_cursor);
begin
  perform public.require_user_id();
  perform public.check_page_limit(p_limit);
  return (
    with remaining as (
      select i as item, i.pack_position,
        row_number() over (order by i.pack_position) as place
      from public.content_items i
      where i.pack_id = p_pack_id and i.pack_position > after_it
      order by i.pack_position
      limit p_limit + 1
    )
    select jsonb_build_object(
      'items', coalesce(
        jsonb_agg(public.content_item_json(r.item) order by r.place)
          filter (where r.place <= p_limit),
        '[]'::jsonb
      ),
      'next_cursor', case when count(*) > p_limit then
        (max(r.pack_position) filter (where r.place = p_limit))::text
      end
    )
    from remaining r
  );
end;
$$;

-- search_content — a page of the content that stands for the emoji
-- [p_query] or whose name has it, by key: { items, next_cursor }, the cursor
-- the last key given. A blank query finds nothing.
create or replace function public.search_content(
  p_query text,
  p_limit int4 default 50,
  p_cursor text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  wanted text := lower(btrim(p_query));
begin
  perform public.require_user_id();
  perform public.check_page_limit(p_limit);
  return (
    with remaining as (
      select i as item, i.key, row_number() over (order by i.key) as place
      from public.content_items i
      where wanted <> ''
        and (i.emoji = wanted or strpos(lower(i.spoken_name), wanted) > 0)
        and (p_cursor is null or i.key > p_cursor)
      order by i.key
      limit p_limit + 1
    )
    select jsonb_build_object(
      'items', coalesce(
        jsonb_agg(public.content_item_json(r.item) order by r.place)
          filter (where r.place <= p_limit),
        '[]'::jsonb
      ),
      'next_cursor', case when count(*) > p_limit then
        max(r.key) filter (where r.place = p_limit)
      end
    )
    from remaining r
  );
end;
$$;

-- describe_content — what each of [p_keys] is, 100 at most, as an array of
-- items; a key there is not is left out.
create or replace function public.describe_content(p_keys text[])
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_user_id();
  if p_keys is null or cardinality(p_keys) > 100 then
    raise exception 'keys must be 100 at most' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(public.content_item_json(i) order by i.key)
    from public.content_items i
    where i.key = any (p_keys)
  ), '[]'::jsonb);
end;
$$;

-- get_content_file — where the file of [p_key] is in the bucket `library`,
-- and how long it is: { path, byte_size }; null when there is none, one named
-- and not uploaded among them.
create or replace function public.get_content_file(p_key text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_user_id();
  return (
    select jsonb_build_object(
      'path', i.storage_path,
      'byte_size', coalesce((o.metadata ->> 'size')::int8, i.byte_size)
    )
    from public.content_items i
    join storage.objects o
      on o.bucket_id = 'library' and o.name = i.storage_path
    where i.key = p_key
  );
end;
$$;

-- get_available_reactions — the reactions there are, in order, as an array of
-- keys.
create or replace function public.get_available_reactions()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.require_user_id();
  return coalesce((
    select jsonb_agg(r.reaction order by r.position)
    from public.available_reactions r
  ), '[]'::jsonb);
end;
$$;

-- --- Access -------------------------------------------------------------------

revoke execute on function public.give_default_packs(int4) from public, anon, authenticated;
revoke execute on function public.users_give_default_packs() from public, anon, authenticated;
revoke execute on function public.content_item_json(public.content_items) from public, anon, authenticated;
revoke execute on function public.check_page_limit(int4) from public, anon, authenticated;
revoke execute on function public.place_of_cursor(text) from public, anon, authenticated;

revoke execute on function public.get_installed_packs(int4, text) from public, anon;
revoke execute on function public.get_pack(text) from public, anon;
revoke execute on function public.get_pack_contents(text, int4, text) from public, anon;
revoke execute on function public.search_content(text, int4, text) from public, anon;
revoke execute on function public.describe_content(text[]) from public, anon;
revoke execute on function public.get_content_file(text) from public, anon;
revoke execute on function public.get_available_reactions() from public, anon;

grant execute on function public.get_installed_packs(int4, text) to authenticated;
grant execute on function public.get_pack(text) to authenticated;
grant execute on function public.get_pack_contents(text, int4, text) to authenticated;
grant execute on function public.search_content(text, int4, text) to authenticated;
grant execute on function public.describe_content(text[]) to authenticated;
grant execute on function public.get_content_file(text) to authenticated;
grant execute on function public.get_available_reactions() to authenticated;
