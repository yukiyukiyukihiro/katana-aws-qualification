import { contractSql } from './owner-shadow-production-contract';

export function preflightQuery() {
  const tables = [
    ['auth', 'users'],
    ['auth', 'sessions'],
    ['auth', 'mfa_amr_claims'],
    ['public', 'learning_state'],
    ['kaq_private', 'learning_accounts'],
    ['kaq_private', 'learning_memberships'],
    ['kaq_private', 'learning_session_grants'],
    ['supabase_migrations', 'schema_migrations'],
  ];
  const values = tables.map(([schema, table]) => `('${schema}','${table}')`).join(',');
  return `with ${contractSql()}, tables(schema_name,table_name) as (values ${values}), privileges as (
    select jsonb_object_agg(schema_name||'.'||table_name,jsonb_build_object(
      'select',has_table_privilege(current_user,format('%I.%I',schema_name,table_name),'SELECT'),
      'update',has_table_privilege(current_user,format('%I.%I',schema_name,table_name),'UPDATE'),
      'insert',has_table_privilege(current_user,format('%I.%I',schema_name,table_name),'INSERT')) order by schema_name,table_name) value from tables
  ), ledger as (
    select coalesce(jsonb_agg(jsonb_build_object('version',version,'name',name,
      'sourceHash',case when statements is null then null else encode(extensions.digest(array_to_string(statements,E'\\n'),'sha256'),'hex') end) order by version),'[]'::jsonb) value
    from supabase_migrations.schema_migrations
  ), contract as (
    select jsonb_build_object('ownerTables',(select value from owner_contract),'privateTables',(select value from private_contract),
      'policies',(select value from policy_contract),'functions',(select value from function_contract)) value
  ) select jsonb_build_object('role',jsonb_build_object('currentUser',current_user,'sessionUser',session_user,
    'superuser',(select rolsuper from pg_roles where rolname=current_user),'bypassRls',(select rolbypassrls from pg_roles where rolname=current_user),
    'inherit',(select rolinherit from pg_roles where rolname=current_user),'createDb',(select rolcreatedb from pg_roles where rolname=current_user),
    'createRole',(select rolcreaterole from pg_roles where rolname=current_user)),
    'ledger',(select value from ledger),'privileges',(select value from privileges),'contract',(select value from contract),
    'contractFingerprint',encode(extensions.digest((select value::text from contract),'sha256'),'hex'),
    'transaction',jsonb_build_object('isolation',current_setting('transaction_isolation'),'readOnly',current_setting('transaction_read_only'))) as result;`;
}

export function readOnlyPreflightFrame() {
  return `begin;
set transaction isolation level serializable read only;
${preflightQuery()}
rollback;
`;
}
