#!/usr/bin/env bash
# The update counter under concurrent writers (run by run.sh, which exports
# the connection and PSQL): eight sessions send messages into two chats that
# share members while a ninth moves a read mark and a reader follows one
# user's log with get_difference. Passes when no writer fails (a deadlock
# would), the reader never meets a hole (every update it is told of follows
# its pts by one, and the state it is answered never passes what it listed),
# every log ends 1..pts, and the counters equal a recount.
set -euo pipefail

WRITERS=8
PER_WRITER=25
q() { "$PSQL" -X -q -v ON_ERROR_STOP=1 "$@"; }

q <<'SQL'
insert into auth.users (id) values ('00000000-0000-0000-0000-000000009304');
insert into public.users (id, auth_id) values
  (9301, null), (9302, null), (9303, null),
  (9304, '00000000-0000-0000-0000-000000009304');
insert into public.chats (id, kind, title) values (9301, 1, 'one'), (9302, 1, 'two');
insert into public.chat_members (chat_id, user_id)
select c, u from unnest(array[9301, 9302]) c, unnest(array[9301, 9302, 9303, 9304]) u;
SQL

# Each user starts with two chat_summary rows (joining the two chats); the
# reader's user receives every message too.
EXPECTED=$((2 + WRITERS * PER_WRITER))

pids=()
for w in $(seq 1 "$WRITERS"); do
  (
    for i in $(seq 1 "$PER_WRITER"); do
      chat=$((9301 + (i + w) % 2))
      sender=$((9301 + w % 2))
      echo "insert into public.messages (chat_id, id, sender_id, created_at, updated_at, content)"
      echo "values ($chat, $((w * 1000 + i)), $sender, now(), now(), 'w$w m$i');"
    done
  ) | q >/dev/null &
  pids+=($!)
done

(
  for i in $(seq 1 40); do
    echo "insert into public.chat_read_state (chat_id, user_id, last_read_message_id)"
    echo "values ($((9301 + i % 2)), 9303, $((i * 200))) on conflict (chat_id, user_id)"
    echo "do update set last_read_message_id = excluded.last_read_message_id;"
  done
) | q >/dev/null &
pids+=($!)

q <<SQL &
do \$\$
declare
  at_pts int8 := 0;
  d jsonb;
  u jsonb;
  deadline timestamptz := clock_timestamp() + interval '60 seconds';
begin
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000009304"}', false);
  loop
    -- A new snapshot per call: the loop sees each commit as it lands.
    d := public.get_difference(at_pts, 7);
    for u in select * from jsonb_array_elements(d -> 'updates') loop
      if (u ->> 'pts')::int8 <> at_pts + 1 then
        raise exception 'hole: pts % after %', u ->> 'pts', at_pts;
      end if;
      at_pts := (u ->> 'pts')::int8;
    end loop;
    if (d -> 'state' ->> 'pts')::int8 <> at_pts then
      raise exception 'state % past the last update listed %', d -> 'state' ->> 'pts', at_pts;
    end if;
    exit when at_pts >= $EXPECTED;
    if clock_timestamp() > deadline then
      raise exception 'reader stopped at % of $EXPECTED', at_pts;
    end if;
    perform pg_sleep(0.002);
  end loop;
end;
\$\$;
SQL
pids+=($!)

status=0
for pid in "${pids[@]}"; do
  wait "$pid" || status=1
done
[[ $status -eq 0 ]] || { echo "  a session failed" >&2; exit 1; }

result="$(q -At <<'SQL'
select
  (select bool_and(ok) from (
    select bool_and(pts = n) and max(pts) = (select s.pts from public.user_sync_state s where s.user_id = t.user_id) as ok
    from (
      select user_id, pts, row_number() over (partition by user_id order by pts) as n
      from public.user_updates where user_id between 9301 and 9304
    ) t
    group by user_id
  ) g)
  and (select count(*) = 4 from public.user_sync_state where user_id between 9301 and 9304 and pts > 0)
  and not exists (
    select 1
    from public.chat_members cm
    where cm.chat_id in (9301, 9302)
      and cm.unread_count <> (
        select count(*) from public.messages m
        where m.chat_id = cm.chat_id and m.id > cm.read_inbox_max_id
          and m.sender_id <> cm.user_id and (m.flags & 2) = 0
      )
  );
SQL
)"
[[ "$result" == "t" ]] || { echo "  logs or counters off after the run" >&2; exit 1; }
