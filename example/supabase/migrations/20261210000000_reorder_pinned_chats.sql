-- The chat list's pinned chats moved by hand: one folder's pinned order.
--
-- reorder_pinned_chats — puts the caller's pinned chats of [p_folder] in the
-- order of [p_chat_ids], as far as they are pinned there: the folder's
-- pinned chats the list does not name keep their places first (pinned
-- since, on another device), the named ones follow in its order, and the
-- other folders' pinned chats keep their ranks. A chat named that is not
-- pinned in the folder is passed over: a move never pins or unpins. A
-- change appends one pinned_order update (the chat_members trigger);
-- answers the caller's pinned chats in order, every folder's.
create or replace function public.reorder_pinned_chats(
  p_folder int2,
  p_chat_ids int4[]
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me int4 := public.require_user_id();
  wanted int4[] := coalesce(p_chat_ids, '{}');
  slots int4[];
  ours int4[];
  sequence int4[];
begin
  if p_folder is null or p_folder not in (0, 1) then
    raise exception 'p_folder must be 0 or 1' using errcode = '22023';
  end if;
  if cardinality(wanted) > 100
    or array_position(wanted, null) is not null
    or cardinality(wanted) <> (select count(distinct c) from unnest(wanted) c) then
    raise exception 'chat_ids must be at most 100 distinct chat ids' using errcode = '22023';
  end if;
  perform public.lock_user_sync(array[me]);

  -- The ranks the folder's pinned chats hold, and those chats, by rank.
  select array_agg(cm.pinned_rank order by cm.pinned_rank),
         array_agg(cm.chat_id order by cm.pinned_rank)
  into slots, ours
  from public.chat_members cm
  where cm.user_id = me and cm.folder = p_folder and cm.pinned_rank is not null;
  if slots is null then
    return '[]'::jsonb;
  end if;

  sequence := coalesce((
    select array_agg(o.c order by o.i)
    from unnest(ours) with ordinality o(c, i)
    where o.c <> all(wanted)
  ), '{}') || coalesce((
    select array_agg(w.c order by w.i)
    from unnest(wanted) with ordinality w(c, i)
    where w.c = any(ours)
  ), '{}');

  update public.chat_members cm
  set pinned_rank = slots[array_position(sequence, cm.chat_id)]
  where cm.user_id = me
    and cm.chat_id = any(ours)
    and cm.pinned_rank is distinct from slots[array_position(sequence, cm.chat_id)];

  return coalesce((
    select jsonb_agg(cm.chat_id order by cm.pinned_rank)
    from public.chat_members cm
    where cm.user_id = me and cm.pinned_rank is not null
  ), '[]'::jsonb);
end;
$$;

revoke execute on function public.reorder_pinned_chats(int2, int4[]) from public, anon;
grant execute on function public.reorder_pinned_chats(int2, int4[]) to authenticated;
