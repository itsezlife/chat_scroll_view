-- The few pgTAP assertions tests/database uses, for a Postgres without the
-- pgtap extension (tests/local/run.sh). `supabase test db` uses the real
-- extension; these keep its names, arguments and TAP output, so one test
-- file runs under both.

create or replace function extensions._tap_next()
returns int4
language plpgsql
as $$
declare
  n int4;
begin
  update pg_temp._tap set run = run + 1 returning run into n;
  return n;
end;
$$;

create or replace function extensions.plan(p_count int4)
returns text
language plpgsql
as $$
begin
  create temp table if not exists _tap (planned int4, run int4, failed int4);
  delete from pg_temp._tap;
  insert into pg_temp._tap values (p_count, 0, 0);
  -- A test may switch to an API role; the count must stay writable.
  grant all on pg_temp._tap to public;
  return '1..' || p_count;
end;
$$;

create or replace function extensions.ok(p_pass boolean, p_description text default '')
returns text
language plpgsql
as $$
declare
  n int4 := extensions._tap_next();
begin
  if coalesce(p_pass, false) then
    return 'ok ' || n || ' - ' || p_description;
  end if;
  update pg_temp._tap set failed = failed + 1;
  return 'not ok ' || n || ' - ' || p_description;
end;
$$;

create or replace function extensions.is(p_have anyelement, p_want anyelement, p_description text default '')
returns text
language plpgsql
as $$
declare
  result text := extensions.ok(p_have is not distinct from p_want, p_description);
begin
  if result like 'not ok%' then
    return result || E'\n#     have: ' || coalesce(p_have::text, 'NULL')
      || E'\n#     want: ' || coalesce(p_want::text, 'NULL');
  end if;
  return result;
end;
$$;

create or replace function extensions.results_eq(p_have text, p_want text, p_description text default '')
returns text
language plpgsql
as $$
declare
  have text[];
  want text[];
  result text;
begin
  execute format('select array_agg(r::text) from (%s) r', p_have) into have;
  execute format('select array_agg(r::text) from (%s) r', p_want) into want;
  result := extensions.ok(have is not distinct from want, p_description);
  if result like 'not ok%' then
    return result || E'\n#     have: ' || coalesce(have::text, 'NULL')
      || E'\n#     want: ' || coalesce(want::text, 'NULL');
  end if;
  return result;
end;
$$;

create or replace function extensions.throws_ok(
  p_sql text,
  p_errcode text,
  p_errmsg text default null,
  p_description text default ''
)
returns text
language plpgsql
as $$
begin
  begin
    execute p_sql;
  exception when others then
    if (p_errcode is null or sqlstate = p_errcode)
      and (p_errmsg is null or sqlerrm = p_errmsg) then
      return extensions.ok(true, p_description);
    end if;
    return extensions.ok(false, p_description)
      || E'\n#     caught: ' || sqlstate || ': ' || sqlerrm;
  end;
  return extensions.ok(false, p_description) || E'\n#     no error raised';
end;
$$;

create or replace function extensions.lives_ok(p_sql text, p_description text default '')
returns text
language plpgsql
as $$
begin
  begin
    execute p_sql;
  exception when others then
    return extensions.ok(false, p_description)
      || E'\n#     died: ' || sqlstate || ': ' || sqlerrm;
  end;
  return extensions.ok(true, p_description);
end;
$$;

create or replace function extensions.has_column(p_schema name, p_table name, p_column name, p_description text default '')
returns text
language sql
as $$
  select extensions.ok(
    exists (
      select 1 from information_schema.columns
      where table_schema = p_schema and table_name = p_table and column_name = p_column
    ),
    p_description
  );
$$;

create or replace function extensions.col_is_null(p_schema name, p_table name, p_column name, p_description text default '')
returns text
language sql
as $$
  select extensions.ok(
    exists (
      select 1 from information_schema.columns
      where table_schema = p_schema and table_name = p_table
        and column_name = p_column and is_nullable = 'YES'
    ),
    p_description
  );
$$;

create or replace function extensions.finish()
returns setof text
language plpgsql
as $$
declare
  t record;
begin
  select * into t from pg_temp._tap;
  if t.run <> t.planned then
    return next '# Looks like you planned ' || t.planned || ' tests but ran ' || t.run;
  end if;
  if t.failed > 0 then
    return next '# Looks like you failed ' || t.failed || ' test of ' || t.run;
  end if;
  return;
end;
$$;

grant execute on all functions in schema extensions to anon, authenticated, service_role;
