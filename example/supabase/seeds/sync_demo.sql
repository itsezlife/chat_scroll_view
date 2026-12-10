-- The chat list of the account sync demo: a second user (the peer) and five
-- more chats beside the history chat, with unread messages, a mention, a
-- pinned chat, a muted one, an archived one and a draft for user 1.
-- Runs last (config.toml), after chat_last_message_backfill.sql.
--
-- Written with the log triggers off, so both users start at pts 0 with an
-- empty log, like the users present when the sync migrations ran; the
-- counters are counted at the end. join_demo puts a new user in every group
-- chat here.

insert into public.users (id, flags, username, first_name, last_name)
values (2, 0, 'peer', 'Demo', 'Peer')
on conflict (id) do nothing;

insert into public.chats (id, kind, title, created_at)
values
  (2, 0, null, now() - interval '30 days'),
  (3, 1, 'Design review', now() - interval '20 days'),
  (4, 1, 'Release planning', now() - interval '20 days'),
  (5, 1, 'Weekend hike', now() - interval '60 days'),
  (6, 1, 'Reading club', now() - interval '10 days')
on conflict (id) do nothing;

alter table public.messages disable trigger messages_write_user_updates;
alter table public.chat_members disable trigger chat_members_write_user_updates;
alter table public.chat_members disable trigger chat_members_write_pinned_order;
alter table public.chat_read_state disable trigger chat_read_state_write_user_updates;

insert into public.chat_members (chat_id, user_id, read_inbox_max_id)
select c.chat_id, u.user_id, 0
from (values (1), (2), (3), (4), (5), (6)) c (chat_id)
cross join (values (1), (2)) u (user_id)
on conflict (chat_id, user_id) do nothing;

-- (chat, id, sender, minutes ago, text, rich_content, reply_to_id)
insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content, rich_content, reply_to_id, flags)
select v.chat_id, v.id, v.sender_id,
  now() - v.minutes * interval '1 minute',
  now() - v.minutes * interval '1 minute',
  v.content, v.rich_content::jsonb, v.reply_to_id,
  case when v.reply_to_id is null then 0 else 128 end
from (values
  (2, 1, 2, 300, 'Hi! Did the build go through?', null, null),
  (2, 2, 1, 290, 'It did, uploading now.', null, null),
  (2, 3, 2, 12, 'Great, ping me when it is up.', null, null),
  (2, 4, 2, 11, 'Also: can you check the list order on resume?', null, null),
  (3, 1, 2, 2000, 'New mockups are in the shared folder.', null, null),
  (3, 2, 1, 1990, 'Looking now.', null, null),
  (3, 3, 2, 45, 'Demo, the header needs another pass.',
    '[{"text":"Demo","style":128,"meta":{"user_id":1}},{"text":", the header needs another pass.","style":0}]', null),
  (3, 4, 2, 40, 'And the empty state too.', null, null),
  (4, 1, 1, 4000, 'Release branch is cut.', null, null),
  (4, 2, 2, 600, 'Changelog draft is ready for review.', null, null),
  (5, 1, 2, 50000, 'Who is in for Saturday?', null, null),
  (5, 2, 1, 49000, 'Count me in.', null, null),
  (6, 1, 2, 3000, 'Next book: pick one by Friday.', null, null),
  (6, 2, 1, 2900, 'I vote for the short one.', null, 1)
) v (chat_id, id, sender_id, minutes, content, rich_content, reply_to_id)
on conflict (chat_id, id) do nothing;

-- Read marks: user 1 keeps the history chat's mark, has read the others up
-- to its own last message (so the peer's later ones are unread); the peer
-- has read everything but the history chat's tail.
update public.chat_members cm
set read_inbox_max_id = coalesce(
  case when cm.chat_id = 1 then (
    select crs.last_read_message_id from public.chat_read_state crs
    where crs.chat_id = 1 and crs.user_id = cm.user_id
  ) end,
  (
    select max(m.id) from public.messages m
    where m.chat_id = cm.chat_id
      and (cm.user_id = 2 or m.sender_id = cm.user_id)
  ),
  0
);

insert into public.chat_read_state (chat_id, user_id, last_read_message_id)
select cm.chat_id, cm.user_id, nullif(cm.read_inbox_max_id, 0)
from public.chat_members cm
where cm.read_inbox_max_id > 0
on conflict (chat_id, user_id) do nothing;

insert into public.message_mentions (chat_id, message_id, user_id)
select m.chat_id, m.id, u.user_id
from public.messages m
cross join lateral unnest(public.message_mentioned_users(m)) as u (user_id)
join public.chat_members cm on cm.chat_id = m.chat_id and cm.user_id = u.user_id
where m.chat_id between 2 and 6 and (m.flags & 2) = 0
on conflict do nothing;

update public.chat_members cm
set read_outbox_max_id = coalesce((
  select max(o.read_inbox_max_id) from public.chat_members o
  where o.chat_id = cm.chat_id and o.user_id <> cm.user_id
), 0);

select public.recount_chat_member(cm.chat_id, cm.user_id) from public.chat_members cm;

-- User 1's list: Release planning pinned and muted, Weekend hike archived,
-- a draft in Reading club.
update public.chat_members set pinned_rank = 1, muted_until = to_timestamp(2147483647)
where chat_id = 4 and user_id = 1;
update public.chat_members set folder = 1
where chat_id = 5 and user_id = 1;
update public.chat_members set draft = '{"text":"I will bring the second volume"}'
where chat_id = 6 and user_id = 1;

update public.chats c
set member_count = (select count(*) from public.chat_members cm where cm.chat_id = c.id);

insert into public.user_sync_state (user_id)
select u.id from public.users u
on conflict (user_id) do nothing;

alter table public.messages enable trigger messages_write_user_updates;
alter table public.chat_members enable trigger chat_members_write_user_updates;
alter table public.chat_members enable trigger chat_members_write_pinned_order;
alter table public.chat_read_state enable trigger chat_read_state_write_user_updates;
