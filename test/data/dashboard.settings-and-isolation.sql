
do $test$
declare
  v_query jsonb := jsonb_build_object(
    'range', jsonb_build_object('from', null, 'to', '2026-03-10T00:00:00Z', 'timezone', 'America/Los_Angeles'),
    'certificationIds', null, 'categories', null, 'modes', null, 'contexts', null, 'formats', null,
    'polarities', null, 'revisions', null, 'unitIds', null
  );
  v_summary jsonb;
  v_settings jsonb := jsonb_build_object(
    'schemaVersion', 1,
    'filters', jsonb_build_object('period','30d','timezone','UTC','certificationIds',null,'categories',null,'modes',null,'contexts',null,'formats',null,'polarities',null,'revisions',null,'unitIds',null),
    'widgets', jsonb_build_array(jsonb_build_object('id','trend-1','kind','trend','visible',true,'width','wide','chart','line','metric','answered','dimension','default','overrides',jsonb_build_object()))
  );
begin
  v_summary := public.dashboard_summary(v_query, 0);
  if v_summary->'total'->>'answered' <> '18' or v_summary->'total'->>'correct' <> '13'
    or v_summary->'duration'->>'count' <> '18'
    or v_summary::text like '%"selected"%' then
    raise exception 'dashboard returned wrong totals or raw answers';
  end if;
  if not exists (select 1 from jsonb_array_elements(v_summary->'groups'->'formats') item where item->>'key' = 'ordering')
    or not exists (select 1 from jsonb_array_elements(v_summary->'groups'->'formats') item where item->>'key' = 'matching')
    or not exists (select 1 from jsonb_array_elements(v_summary->'groups'->'contexts') item where item->>'key' = 'lesson-final') then
    raise exception 'dashboard did not derive format or context';
  end if;
  if not exists (select 1 from jsonb_array_elements(v_summary->'daily') item where item->>'date' = '2026-03-07' and item->>'answered' = '17') then
    raise exception 'IANA daily aggregation did not preserve the DST-side date boundary';
  end if;
  if v_summary->'exams'->0->'submittedAt' is distinct from 'null'::jsonb
    or v_summary->'exams'->0->>'lastAnsweredAt' <> '2026-03-08T07:30:00+00:00' then
    raise exception 'legacy submitted timestamp was invented or answer time lost';
  end if;
  if v_summary->'lessonFinals'->0->'stats'->>'answered' <> '12' or v_summary->'lessonFinals'->0->'allAnswers'->>'answered' <> '12'
    or v_summary->'lessonFinals'->0->'allAnswers'->>'correct' <> '10'
    or v_summary->'lessonFinals'->0->>'score' <> '10' or v_summary->'lessonFinals'->0->>'requiredScore' <> '10' then
    raise exception 'lesson final aggregate is wrong';
  end if;
  if v_summary->'duration'->'bins' <> jsonb_build_array(
    jsonb_build_object('lowerMs',0,'upperMs',1000,'count',1),
    jsonb_build_object('lowerMs',1000,'upperMs',5000,'count',3),
    jsonb_build_object('lowerMs',5000,'upperMs',10000,'count',6),
    jsonb_build_object('lowerMs',10000,'upperMs',30000,'count',4),
    jsonb_build_object('lowerMs',30000,'upperMs',60000,'count',1),
    jsonb_build_object('lowerMs',60000,'upperMs',120000,'count',1),
    jsonb_build_object('lowerMs',120000,'upperMs',300000,'count',1),
    jsonb_build_object('lowerMs',300000,'upperMs',null,'count',1)
  ) then
    raise exception 'dashboard duration bins do not match the public contract';
  end if;
  if not exists (
    select 1 from jsonb_array_elements(v_summary->'review') item
    where item->>'questionId' = 'practice-order' and item->>'answered' = '2' and item->>'incorrectCount' = '1'
  ) then
    raise exception 'review queue did not use event id as the same-time tie breaker';
  end if;
  if public.load_dashboard_settings(0) <> jsonb_build_object('revision',0,'settings',null) then raise exception 'initial dashboard settings are wrong'; end if;
  if public.save_dashboard_settings(v_settings,0,0)->>'revision' <> '1'
    or public.save_dashboard_settings(v_settings,0,0)->>'revision' <> '1' then raise exception 'settings retry was not idempotent'; end if;
  begin perform public.save_dashboard_settings(jsonb_set(v_settings,'{widgets,0,metric}','"durationMs"'),0,0); raise exception 'stale settings overwrite accepted'; exception when sqlstate 'PT412' then null; end;
  begin perform public.save_dashboard_settings(v_settings || jsonb_build_object('unknown',true),1,0); raise exception 'unknown settings field accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.save_dashboard_settings(jsonb_set(v_settings,'{schemaVersion}','"1"'),1,0); raise exception 'string settings schema version accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.save_dashboard_settings(jsonb_set(v_settings,'{widgets,0,chart}','"donut"'),1,0); raise exception 'incompatible widget chart accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.save_dashboard_settings(jsonb_set(v_settings,'{widgets,0,chart}','"stacked"'),1,0); raise exception 'incompatible stacked widget metric accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.save_dashboard_settings(null,1,0); raise exception 'SQL null dashboard settings accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.dashboard_summary(v_query || jsonb_build_object('unknown',true),0); raise exception 'unknown query field accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.dashboard_summary(v_query - 'formats',0); raise exception 'missing query field accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.dashboard_summary(null,0); raise exception 'SQL null query accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.dashboard_summary(jsonb_set(v_query,'{formats}','[]'::jsonb),0); raise exception 'empty query filter accepted'; exception when sqlstate '22023' then null; end;
  begin perform public.dashboard_summary(v_query,1); raise exception 'stale dashboard generation accepted'; exception when sqlstate 'PT409' then null; end;
  v_summary := public.dashboard_summary(jsonb_set(v_query,'{range,from}','"2026-03-08T07:00:00Z"'),0);
  if v_summary->'total'->>'answered' <> '17' then raise exception 'UTC half-open range did not exclude pre-boundary event'; end if;
  v_summary := public.dashboard_summary(jsonb_set(v_query,'{categories}',jsonb_build_array('security')),0);
  if v_summary->'lessonFinals'->0->'stats'->>'answered' <> '1' or v_summary->'lessonFinals'->0->'allAnswers'->>'answered' <> '12' then
    raise exception 'session scoped and full answer stats were mixed';
  end if;
  if public.dashboard_summary(jsonb_set(v_query,'{certificationIds}',jsonb_build_array('fundamentals')),0)->'total'->>'answered' <> '13' then
    raise exception 'certification filter did not scope fundamentals';
  end if;
  if public.dashboard_summary(jsonb_set(v_query,'{modes}',jsonb_build_array('review')),0)->'total'->>'answered' <> '2' then
    raise exception 'mode filter did not scope review';
  end if;
  if public.dashboard_summary(jsonb_set(v_query,'{contexts}',jsonb_build_array('lesson-checkpoint')),0)->'total'->>'answered' <> '1' then
    raise exception 'context filter did not scope checkpoint';
  end if;
  if public.dashboard_summary(jsonb_set(v_query,'{formats}',jsonb_build_array('matching')),0)->'total'->>'answered' <> '2' then
    raise exception 'format filter did not use catalog-derived matching values';
  end if;
  if public.dashboard_summary(jsonb_set(v_query,'{polarities}',jsonb_build_array('unspecified')),0)->'total'->>'answered' <> '2' then
    raise exception 'polarity filter did not retain unspecified values';
  end if;
  if public.dashboard_summary(jsonb_set(v_query,'{revisions}',jsonb_build_array(jsonb_build_object('sourceVersion','2026-02','questionRevision',2))),0)->'total'->>'answered' <> '1' then
    raise exception 'source revision pair filter did not scope answers';
  end if;
  v_summary := public.dashboard_summary(jsonb_set(v_query,'{certificationIds}',jsonb_build_array('none')),0);
  if v_summary->'total'->>'answered' <> '0' or v_summary->'total'->'accuracy' is distinct from 'null'::jsonb
    or v_summary->'duration'->'min' is distinct from 'null'::jsonb then
    raise exception 'empty dashboard result fabricated a measurement';
  end if;
  v_summary := public.dashboard_summary(jsonb_set(v_query,'{unitIds}',jsonb_build_array('dashboard-unit')),0);
  if v_summary->'total'->>'answered' <> '13' then raise exception 'unit filter did not scope lesson events'; end if;
end $test$;

reset role;
set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub','b1111111-1111-4111-8111-111111111111','role','authenticated')::text, true);
