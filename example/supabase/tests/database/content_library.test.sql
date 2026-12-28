-- The content library: the packs a user has, a pack and its pages, the
-- search, what a key is, where its file is, the reactions there are; the
-- packs a new user is given; RLS and grants, Storage's too.
-- Run: supabase test db (or tests/local/run.sh)
begin;
create extension if not exists pgtap with schema extensions;

select plan(47);

-- The seeds may have filled the library: the tests see their own alone.
delete from public.content_items;
delete from public.content_packs;
delete from public.available_reactions;
delete from storage.objects where bucket_id = 'library';

-- A (9701) has two packs, B (9702) none; 9709 is signed in and joined as
-- nobody.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000009701'),
  ('00000000-0000-0000-0000-000000009702'),
  ('00000000-0000-0000-0000-000000009709');
insert into public.users (id, auth_id) values
  (9701, '00000000-0000-0000-0000-000000009701'),
  (9702, '00000000-0000-0000-0000-000000009702');

insert into public.content_packs (id, kind, title, cover, official) values
  ('dogs', 'stickers', 'Dogs', 'document:corgi', true),
  ('cats', 'emoji', 'Cats', null, false),
  ('others', 'stickers', 'Nobody''s', null, false);
insert into public.content_items (
  key, pack_id, pack_position, semantic_kind, media_form, animated, width, height,
  byte_size, preview, spoken_name, mime_type, emoji, storage_path
) values
  ('document:poodle', 'dogs', 0, 'sticker', 'still', false, 512, 512, 10,
    '{"outline": "M0 0", "width": 100, "height": 90}', 'a poodle', null, null, 'dogs/poodle.png'),
  ('document:corgi', 'dogs', 1, 'sticker', 'video', true, null, null, 20,
    null, 'A 100% Corgi', 'video/webm', null, 'dogs/corgi.webm'),
  ('document:beagle', 'dogs', 2, 'sticker', 'still', false, null, null, null,
    null, 'a beagle', null, null, null),
  ('document:manx', 'cats', 0, 'custom_emoji', 'still', false, null, null, null,
    null, 'a manx', null, U&'\+01F408', null),
  ('document:wave', null, null, 'gif', 'video', true, null, null, null,
    null, 'a wave', 'video/mp4', null, 'clips/wave.mp4');
insert into public.user_packs (user_id, pack_id, position) values
  (9701, 'cats', 0), (9701, 'dogs', 1);
insert into storage.objects (bucket_id, name, metadata) values
  ('library', 'dogs/poodle.png', '{"size": 11}'),
  ('library', 'dogs/corgi.webm', null);
insert into public.available_reactions (reaction, position) values
  ('unicode:1F44D', 1), ('unicode:2764-FE0F', 0);

create function pg_temp.act_as(p_user int4) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object(
    'sub', '00000000-0000-0000-0000-00000000' || p_user, 'role', 'authenticated'
  )::text, true);
$$;

select pg_temp.act_as(9701);
set local role authenticated;

-- --- The packs the user has ----------------------------------------------------

select is(
  public.get_installed_packs(1),
  '{"packs": [{"id": "cats", "title": "Cats"}], "next_cursor": "0"}'::jsonb,
  'the first page, in the user''s order'
);
select is(
  public.get_installed_packs(1, '0'),
  '{"packs": [{"id": "dogs", "title": "Dogs"}], "next_cursor": null}'::jsonb,
  'the next one, the last'
);
select is(
  public.get_installed_packs(2) -> 'next_cursor', 'null'::jsonb,
  'a page the list ends with has no next'
);
select throws_ok(
  $$select public.get_installed_packs(0)$$, '22023', null, 'a page of none'
);
select throws_ok(
  $$select public.get_installed_packs(101)$$, '22023', null, 'a page over the limit'
);
select throws_ok(
  $$select public.get_installed_packs(1, 'x')$$, '22023', null, 'a cursor that is none'
);

-- --- A pack --------------------------------------------------------------------

select is(
  public.get_pack('dogs') - 'items',
  '{"id": "dogs", "kind": "stickers", "title": "Dogs", "cover": "document:corgi", "official": true}'::jsonb,
  'a pack'
);
select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(public.get_pack('dogs') -> 'items') i),
  '["document:poodle", "document:corgi", "document:beagle"]'::jsonb,
  'what it holds, in its order'
);
select is(
  public.get_pack('dogs') #> '{items,0}',
  '{"key": "document:poodle", "semantic_kind": "sticker", "media_form": "still",
    "animated": false, "tintable": false, "locked": false, "streamable": false,
    "width": 512, "height": 512, "byte_size": 10, "duration_ms": null,
    "preview": {"outline": "M0 0", "width": 100, "height": 90},
    "spoken_name": "a poodle", "shortcode": null, "pack_id": "dogs",
    "file_name": null, "mime_type": null, "emoji": null}'::jsonb,
  'an item, every fact of it and not where its file is'
);
select is(public.get_pack('others') -> 'items', '[]'::jsonb, 'an empty pack, not installed');
select is(public.get_pack('none'), null, 'no such pack is null');

select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(public.get_pack_contents('dogs', 2) -> 'items') i),
  '["document:poodle", "document:corgi"]'::jsonb,
  'a page of a pack'
);
select is(public.get_pack_contents('dogs', 2) ->> 'next_cursor', '1', 'its next');
select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(public.get_pack_contents('dogs', 2, '1') -> 'items') i),
  '["document:beagle"]'::jsonb,
  'the page after it'
);
select is(
  public.get_pack_contents('dogs', 2, '1') -> 'next_cursor', 'null'::jsonb, 'the last'
);
select is(
  public.get_pack_contents('none', 2),
  '{"items": [], "next_cursor": null}'::jsonb,
  'no such pack holds nothing'
);
select throws_ok(
  $$select public.get_pack_contents('dogs', 2, '-1')$$, '22023', null, 'a cursor that is none'
);

-- --- The search ------------------------------------------------------------------

select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(public.search_content('A ', 3) -> 'items') i),
  '["document:beagle", "document:corgi", "document:manx"]'::jsonb,
  'by the name, whatever its case, in the order of the keys'
);
select is(public.search_content('a', 3) ->> 'next_cursor', 'document:manx', 'its next');
select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(
    public.search_content('a', 3, 'document:manx') -> 'items') i),
  '["document:poodle", "document:wave"]'::jsonb,
  'the page after it, content of no pack among it'
);
select is(
  public.search_content('a', 3, 'document:manx') -> 'next_cursor', 'null'::jsonb, 'the last'
);
select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(public.search_content('0%', 3) -> 'items') i),
  '["document:corgi"]'::jsonb,
  'a wildcard is a letter like another'
);
select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(
    public.search_content(U&'\+01F408', 3) -> 'items') i),
  '["document:manx"]'::jsonb,
  'by the emoji it stands for'
);
select is(
  public.search_content('  ', 3),
  '{"items": [], "next_cursor": null}'::jsonb,
  'nothing is asked, nothing found'
);

-- --- What a key is, and its file ------------------------------------------------

select is(
  (select jsonb_agg(i -> 'key') from jsonb_array_elements(
    public.describe_content(array['document:wave', 'document:none', 'document:manx'])) i),
  '["document:manx", "document:wave"]'::jsonb,
  'the keys there are, one there is not left out'
);
select is(public.describe_content(array[]::text[]), '[]'::jsonb, 'no keys');
select throws_ok(
  $$select public.describe_content(array(select 'document:' || n from generate_series(1, 101) n))$$,
  '22023', null, 'more keys than one call takes'
);

select is(
  public.get_content_file('document:poodle'),
  '{"path": "dogs/poodle.png", "byte_size": 11}'::jsonb,
  'where a file is, and its length as stored'
);
select is(
  public.get_content_file('document:corgi') -> 'byte_size', '20'::jsonb,
  'the length the item declares where Storage says none'
);
select is(public.get_content_file('document:wave'), null, 'a file not uploaded is none');
select is(public.get_content_file('document:beagle'), null, 'an item without one has none');
select is(public.get_content_file('document:none'), null, 'nor has a key there is not');

-- --- The reactions ----------------------------------------------------------------

select is(
  public.get_available_reactions(),
  '["unicode:2764-FE0F", "unicode:1F44D"]'::jsonb,
  'the reactions, in their order'
);

-- --- Who may ------------------------------------------------------------------------

select is((select count(*)::int from public.user_packs), 2, 'the user''s own packs are read');
select is((select count(*)::int from storage.objects where bucket_id = 'library'), 2,
  'the files are read by a user');
select throws_ok(
  $$insert into public.user_packs values (9701, 'others', 5)$$, '42501', null,
  'nobody writes the list straight'
);
select throws_ok(
  $$delete from public.content_items$$, '42501', null, 'nor the content'
);
select throws_ok(
  $$insert into public.available_reactions values ('unicode:1F525', 9)$$, '42501', null,
  'nor the reactions'
);
select throws_ok(
  $$select public.give_default_packs(9701)$$, '42501', null, 'nor gives packs'
);

select pg_temp.act_as(9702);
select is(
  public.get_installed_packs(1),
  '{"packs": [], "next_cursor": null}'::jsonb,
  'another user has none'
);
select is((select count(*)::int from public.user_packs), 0, 'and reads none of the first''s');

select pg_temp.act_as(9709);
select throws_ok(
  $$select public.get_installed_packs(1)$$, '28000', null, 'one joined as nobody is refused'
);
select is((select count(*)::int from storage.objects where bucket_id = 'library'), 0,
  'and reads no file: the same answer as the functions''');

set local role anon;
select throws_ok($$select public.get_pack('dogs')$$, '42501', null, 'nor does one not signed in');

-- --- The packs a new user is given ------------------------------------------------

reset role;
update public.content_packs set default_rank = case id when 'dogs' then 1 when 'cats' then 2 end;
insert into public.users (id) values (9703);
select results_eq(
  $$select pack_id, position from public.user_packs where user_id = 9703 order by position$$,
  $$values ('dogs'::text, 0), ('cats'::text, 1)$$,
  'a new user has the default packs, by rank'
);
insert into public.user_packs values (9702, 'others', 4);
select public.give_default_packs();
select public.give_default_packs();
select results_eq(
  $$select pack_id, position from public.user_packs where user_id = 9702 order by position$$,
  $$values ('others'::text, 4), ('dogs'::text, 5), ('cats'::text, 6)$$,
  'given to everyone, they go after those a user has, once'
);
select results_eq(
  $$select pack_id, position from public.user_packs where user_id = 9701 order by position$$,
  $$values ('cats'::text, 0), ('dogs'::text, 1)$$,
  'who has them keeps their order'
);

select * from finish();
rollback;
