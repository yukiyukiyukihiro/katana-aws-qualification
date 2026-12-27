begin;
create temporary table foundation_checks (name text primary key) on commit drop;
create function pg_temp.check_foundation(label text, passed boolean) returns void language plpgsql as $$
begin
  if passed is distinct from true then raise exception 'Foundation assertion failed: %', label; end if;
  insert into foundation_checks values (label);
end $$;
create function pg_temp.reject_foundation(label text, statement text, expected text) returns void language plpgsql as $$
declare actual text;
begin
  begin
    execute statement;
  exception when others then
    get stacked diagnostics actual = returned_sqlstate;
    if actual <> expected then raise exception 'Foundation % expected SQLSTATE %, received %', label, expected, actual; end if;
    perform pg_temp.check_foundation(label, true);
    return;
  end;
  raise exception 'Foundation accepted invalid input: %', label;
end $$;
create function pg_temp.reject_patch(label text, relation text, patch jsonb, expected text default '23514')
returns void language plpgsql as $$
declare original jsonb;
begin
  execute format('select to_jsonb(row) from kaq_private.%I row limit 1', relation) into strict original;
  perform pg_temp.reject_foundation(label, format(
    'insert into kaq_private.%1$I select * from jsonb_populate_record(null::kaq_private.%1$I, %2$L::jsonb)',
    relation, original || patch), expected);
end $$;
create function pg_temp.check_private_acl() returns void language plpgsql as $$
declare relation record; role_name text; count_tables integer := 0;
begin
  foreach role_name in array array['anon', 'authenticated', 'service_role'] loop
    perform pg_temp.check_foundation('schema_denied_' || role_name,
      not has_schema_privilege(role_name, 'kaq_private', 'USAGE, CREATE'));
  end loop;
  for relation in select oid, relname, relrowsecurity from pg_class
    where relnamespace = 'kaq_private'::regnamespace and relkind = 'r' order by relname loop
    count_tables := count_tables + 1;
    perform pg_temp.check_foundation('rls_' || relation.relname, relation.relrowsecurity);
    execute format('select pg_temp.check_foundation(%L, not exists(select 1 from kaq_private.%I))',
      'empty_' || relation.relname, relation.relname);
    foreach role_name in array array['anon', 'authenticated', 'service_role'] loop
      perform pg_temp.check_foundation('table_denied_' || role_name || '_' || relation.relname,
        not has_table_privilege(role_name, relation.oid, 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER'));
      begin
        execute format('set local role %I', role_name);
        execute format('select 1 from kaq_private.%I limit 0', relation.relname);
        raise exception 'Private read allowed';
      exception when insufficient_privilege then null;
      end;
      perform pg_temp.check_foundation('actual_read_denied_' || role_name || '_' || relation.relname, true);
    end loop;
  end loop;
  perform pg_temp.check_foundation('ten_private_tables', count_tables = 10);
  perform pg_temp.check_foundation('no_private_rpc', not exists(
    select 1 from pg_proc where pronamespace = 'kaq_private'::regnamespace));
  perform pg_temp.check_foundation('no_private_policies', not exists(
    select 1 from pg_policies where schemaname = 'kaq_private'));
end $$;
select pg_temp.check_private_acl();
