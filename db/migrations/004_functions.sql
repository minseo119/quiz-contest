-- T5: 호출하는 DB 함수 16개 [설계 3.4.2]
-- 모두 security definer, search_path = ''. 호출자는 auth.uid()로만 안다.
-- 규칙에 어긋나면 '막힘: 까닭'으로 거절한다 [설계 2.3].

------------------------------------------------------------------------
-- 역할 선택 [공고 §2.1, PRD R-ROLE-1~3·7]
------------------------------------------------------------------------
create or replace function public.qz_set_role(p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_meta jsonb;
  v_name text;
begin
  if v_uid is null then
    raise exception '막힘: 로그인이 필요함';
  end if;
  if p_role is null or p_role not in ('setter', 'player') then
    raise exception '막힘: 역할은 setter 또는 player만 고를 수 있음';
  end if;
  if exists (select 1 from public.qz_profiles p where p.user_id = v_uid) then
    raise exception '막힘: 역할은 바꿀 수 없음';
  end if;

  -- 표시 이름: full_name → name → user_name → 「사용자」. 이메일은 쓰지 않는다.
  select u.raw_user_meta_data into v_meta from auth.users u where u.id = v_uid;
  v_name := coalesce(
    nullif(btrim(v_meta ->> 'full_name'), ''),
    nullif(btrim(v_meta ->> 'name'), ''),
    nullif(btrim(v_meta ->> 'user_name'), ''),
    '사용자'
  );
  if v_name like '%@%' then
    v_name := '사용자';
  end if;

  insert into public.qz_profiles (user_id, display_name, role)
  values (v_uid, left(v_name, 40), p_role)
  on conflict (user_id) do nothing;
  if not found then
    raise exception '막힘: 역할은 바꿀 수 없음';
  end if;
end;
$$;

------------------------------------------------------------------------
-- 대회 개최·수정 [공고 §2.2-1·3, §2.6.10]
------------------------------------------------------------------------
create or replace function public.qz_create_contest(p_title text, p_starts text, p_ends text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_title  text := btrim(coalesce(p_title, ''));
  v_starts timestamptz;
  v_ends   timestamptz;
  v_id     uuid;
begin
  perform public.qz_require_role('setter');
  if char_length(v_title) not between 1 and 100 then
    raise exception '막힘: 대회 이름은 1~100자여야 함';
  end if;
  v_starts := public.qz_parse_kst(p_starts);
  v_ends := public.qz_parse_kst(p_ends);
  if v_starts <= now() then
    raise exception '막힘: 시작 시각은 지금 이후여야 함';
  end if;
  if v_ends - v_starts < interval '6 minutes' or v_ends - v_starts > interval '24 hours' then
    raise exception '막힘: 대회 길이는 6분 이상 24시간 이하여야 함';
  end if;

  insert into public.qz_contests (setter_id, title, starts_at, ends_at)
  values (auth.uid(), v_title, v_starts, v_ends)
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public.qz_update_contest(p_id uuid, p_title text, p_starts text, p_ends text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_title  text := btrim(coalesce(p_title, ''));
  v_starts timestamptz;
  v_ends   timestamptz;
begin
  perform public.qz_require_role('setter');
  perform public.qz_require_owner_before_start(p_id);
  if char_length(v_title) not between 1 and 100 then
    raise exception '막힘: 대회 이름은 1~100자여야 함';
  end if;
  v_starts := public.qz_parse_kst(p_starts);
  v_ends := public.qz_parse_kst(p_ends);
  if v_starts <= now() then
    raise exception '막힘: 시작 시각은 지금 이후여야 함';
  end if;
  if v_ends - v_starts < interval '6 minutes' or v_ends - v_starts > interval '24 hours' then
    raise exception '막힘: 대회 길이는 6분 이상 24시간 이하여야 함';
  end if;

  update public.qz_contests c
  set title = v_title, starts_at = v_starts, ends_at = v_ends
  where c.id = p_id;
end;
$$;

------------------------------------------------------------------------
-- 자료 [공고 §2.5-3·4]
------------------------------------------------------------------------
create or replace function public.qz_save_source(p_contest_id uuid, p_text text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.qz_require_role('setter');
  perform public.qz_require_owner_before_start(p_contest_id);
  if btrim(coalesce(p_text, '')) = '' then
    raise exception '막힘: 자료가 비어 있음';
  end if;

  insert into public.qz_contest_sources (contest_id, source_text, updated_at)
  values (p_contest_id, p_text, now())
  on conflict (contest_id) do update
    set source_text = excluded.source_text, updated_at = excluded.updated_at;

  -- 근거 문장이 새 자료에 없는 승인된 문항은 초안으로 되돌린다
  update public.qz_questions q
  set approved = false, updated_at = now()
  where q.contest_id = p_contest_id
    and q.approved
    and (btrim(coalesce(q.evidence, '')) = '' or strpos(p_text, btrim(q.evidence)) = 0);
end;
$$;

------------------------------------------------------------------------
-- 문항 저장·삭제·승인 [공고 §2.2-1·2·3, §2.5-3, PRD R-APV]
------------------------------------------------------------------------
create or replace function public.qz_save_question(
  p_contest_id uuid,
  p_question_id uuid,
  p_body text,
  p_choices text[],
  p_correct integer,
  p_criterion text,
  p_evidence text,
  p_evidence_source text,
  p_origin text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_origin text := coalesce(p_origin, 'manual');
  v_id     uuid;
begin
  perform public.qz_require_role('setter');
  perform public.qz_require_owner_before_start(p_contest_id);
  if btrim(coalesce(p_body, '')) = '' then
    raise exception '막힘: 문항 본문이 비어 있음';
  end if;
  if p_choices is null or array_ndims(p_choices) is distinct from 1
     or array_lower(p_choices, 1) <> 1 or array_length(p_choices, 1) <> 4 then
    raise exception '막힘: 선택지는 4개여야 함';
  end if;
  if p_correct is null or p_correct not between 1 and 4 then
    raise exception '막힘: 정답은 1~4번 가운데 하나여야 함';
  end if;
  if v_origin not in ('manual', 'ai') then
    raise exception '막힘: 문항 출처 값이 틀림';
  end if;

  if p_question_id is null then
    insert into public.qz_questions
      (contest_id, body, choices, correct_choice, approved, criterion, evidence, evidence_source, origin)
    values
      (p_contest_id, p_body, p_choices, p_correct, false, p_criterion, p_evidence, p_evidence_source, v_origin)
    returning id into v_id;
  else
    -- 수정하면 승인을 되돌린다 [PRD F-Q-7]
    update public.qz_questions q
    set body = p_body, choices = p_choices, correct_choice = p_correct, approved = false,
        criterion = p_criterion, evidence = p_evidence, evidence_source = p_evidence_source,
        updated_at = now()
    where q.id = p_question_id and q.contest_id = p_contest_id
    returning q.id into v_id;
    if v_id is null then
      raise exception '막힘: 이 대회의 문항이 아님';
    end if;
  end if;
  return v_id;
end;
$$;

create or replace function public.qz_delete_question(p_question_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_contest_id uuid;
begin
  perform public.qz_require_role('setter');
  select q.contest_id into v_contest_id from public.qz_questions q where q.id = p_question_id;
  if v_contest_id is null then
    raise exception '막힘: 자기 대회가 아님';
  end if;
  perform public.qz_require_owner_before_start(v_contest_id);
  delete from public.qz_questions q where q.id = p_question_id;
end;
$$;

create or replace function public.qz_approve_question(p_question_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_contest_id uuid;
  v_q          public.qz_questions;
  v_source     text;
begin
  perform public.qz_require_role('setter');
  select q.contest_id into v_contest_id from public.qz_questions q where q.id = p_question_id;
  if v_contest_id is null then
    raise exception '막힘: 자기 대회가 아님';
  end if;
  perform public.qz_require_owner_before_start(v_contest_id);
  select q.* into v_q from public.qz_questions q where q.id = p_question_id for update;

  if v_q.approved then
    raise exception '막힘: 이미 승인된 문항임';
  end if;

  -- 1. 최상급 표현에는 판단 기준
  if (public.qz_has_superlative(v_q.body)
      or exists (select 1 from unnest(v_q.choices) as ch(t) where public.qz_has_superlative(ch.t)))
     and btrim(coalesce(v_q.criterion, '')) = '' then
    raise exception '막힘: 최상급 표현에는 판단 기준이 필요함';
  end if;

  -- 2. 근거 문장이 자료에 글자 그대로 있어야 함
  select s.source_text into v_source from public.qz_contest_sources s where s.contest_id = v_q.contest_id;
  if btrim(coalesce(v_q.evidence, '')) = '' or v_source is null
     or strpos(v_source, btrim(v_q.evidence)) = 0 then
    raise exception '막힘: 근거 문장이 자료에 없음';
  end if;

  -- 3. 근거의 출처
  if btrim(coalesce(v_q.evidence_source, '')) = '' then
    raise exception '막힘: 근거의 출처가 없음';
  end if;

  -- 4. 선택지 4개가 비어 있지 않고 서로 다름
  if exists (select 1 from unnest(v_q.choices) as ch(t) where btrim(coalesce(ch.t, '')) = '')
     or (select count(distinct btrim(ch.t)) from unnest(v_q.choices) as ch(t)) <> 4 then
    raise exception '막힘: 선택지가 서로 같음';
  end if;

  update public.qz_questions q set approved = true, updated_at = now() where q.id = p_question_id;
end;
$$;

------------------------------------------------------------------------
-- 대회 목록·대회 정보 (외부인도 부름) [공고 §2.1, §2.6.1]
------------------------------------------------------------------------
create or replace function public.qz_list_contests()
returns table (id uuid, title text, starts_at timestamptz, ends_at timestamptz, status text)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.title, c.starts_at, c.ends_at,
         case when now() < c.starts_at then 'before'
              when now() < c.ends_at then 'running'
              else 'ended' end
  from public.qz_contests c
  order by c.starts_at desc, c.created_at desc;
$$;

create or replace function public.qz_contest_view(p_contest_id uuid)
returns table (
  id uuid,
  title text,
  starts_at timestamptz,
  ends_at timestamptz,
  server_now timestamptz,
  reveal_at timestamptz,
  status text,
  approved_count integer,
  is_owner boolean,
  my_attempt_status text
)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.title, c.starts_at, c.ends_at, now(),
         c.ends_at + interval '5 minutes',
         case when now() < c.starts_at then 'before'
              when now() < c.ends_at then 'running'
              else 'ended' end,
         (select count(*)::integer from public.qz_questions q where q.contest_id = c.id and q.approved),
         coalesce(c.setter_id = auth.uid(), false),
         (select case when a.submitted_at is null then 'in_progress'
                      when a.is_late then 'late'
                      else 'submitted' end
          from public.qz_attempts a
          where a.contest_id = c.id and a.player_id = auth.uid())
  from public.qz_contests c
  where c.id = p_contest_id;
$$;

------------------------------------------------------------------------
-- 응시 [공고 §2.1, §2.2-3·4·5·7·8]
------------------------------------------------------------------------
create or replace function public.qz_start_attempt(p_contest_id uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid     uuid := auth.uid();
  v_contest public.qz_contests;
  v_count   integer;
  v_id      uuid;
begin
  perform public.qz_require_role('player');
  -- 출제자의 수정(for update)과 겹치지 않게 대회 행을 잠근다
  select c.* into v_contest from public.qz_contests c where c.id = p_contest_id for share;
  if not found then
    raise exception '막힘: 대회가 없음';
  end if;
  if v_contest.setter_id = v_uid then
    raise exception '막힘: 자기 대회에는 응시할 수 없음';
  end if;
  if now() < v_contest.starts_at or now() >= v_contest.ends_at then
    raise exception '막힘: 진행 중인 대회가 아님';
  end if;
  select count(*) into v_count from public.qz_questions q where q.contest_id = p_contest_id and q.approved;
  if v_count not between 5 and 20 then
    raise exception '막힘: 승인된 문항이 5~20개가 아님';
  end if;
  if exists (select 1 from public.qz_attempts a where a.contest_id = p_contest_id and a.player_id = v_uid) then
    raise exception '막힘: 이미 응시함';
  end if;

  begin
    insert into public.qz_attempts (contest_id, player_id, started_at)
    values (p_contest_id, v_uid, now())
    returning id into v_id;
  exception when unique_violation then
    raise exception '막힘: 이미 응시함';
  end;

  -- 승인된 문항 전체를 섞어 넣고, 문항마다 선택지 순서도 따로 섞는다
  insert into public.qz_attempt_items (attempt_id, question_id, position, choice_order)
  select v_id, q.id, (row_number() over (order by random()))::smallint, o.ord
  from public.qz_questions q
  cross join lateral (
    select array_agg(n::smallint order by random()) as ord
    from generate_series(1, 4) as g(n)
    where q.id is not null  -- 문항마다 따로 섞이게 바깥 행을 참조한다
  ) o
  where q.contest_id = p_contest_id and q.approved;

  return v_id;
end;
$$;

create or replace function public.qz_get_attempt(p_contest_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid     uuid := auth.uid();
  v_attempt public.qz_attempts;
  v_items   jsonb;
begin
  if v_uid is null then
    raise exception '막힘: 로그인이 필요함';
  end if;
  select a.* into v_attempt from public.qz_attempts a
  where a.contest_id = p_contest_id and a.player_id = v_uid;
  if not found then
    return null;
  end if;

  -- 미제출이면 문항을 돌려준다(제한 시간이 지나도). 정답·판단 기준·근거·출처는 담지 않는다.
  if v_attempt.submitted_at is null then
    select coalesce(jsonb_agg(jsonb_build_object(
             'question_id', i.question_id,
             'position', i.position,
             'body', q.body,
             'choices', (select jsonb_agg(jsonb_build_object('no', o.n, 'text', q.choices[o.n]) order by o.k)
                         from unnest(i.choice_order) with ordinality as o(n, k))
           ) order by i.position), '[]'::jsonb)
    into v_items
    from public.qz_attempt_items i
    join public.qz_questions q on q.id = i.question_id
    where i.attempt_id = v_attempt.id;
  else
    v_items := '[]'::jsonb;
  end if;

  return jsonb_build_object(
    'attempt_id', v_attempt.id,
    'status', case when v_attempt.submitted_at is null then 'in_progress'
                   when v_attempt.is_late then 'late' else 'submitted' end,
    'started_at', v_attempt.started_at,
    'deadline', v_attempt.started_at + interval '300 seconds',
    'server_now', now(),
    'leave_count', v_attempt.leave_count,
    'score', v_attempt.score,
    'questions', v_items
  );
end;
$$;

create or replace function public.qz_record_leave(p_attempt_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count integer;
begin
  if auth.uid() is null then
    raise exception '막힘: 로그인이 필요함';
  end if;
  update public.qz_attempts a
  set leave_count = a.leave_count + 1
  where a.id = p_attempt_id and a.player_id = auth.uid() and a.submitted_at is null
  returning a.leave_count into v_count;
  if v_count is null then
    raise exception '막힘: 기록할 수 있는 응시가 아님';
  end if;
  return v_count;
end;
$$;

create or replace function public.qz_submit_attempt(p_attempt_id uuid, p_answers jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_attempt public.qz_attempts;
  v_answers jsonb := coalesce(p_answers, '{}'::jsonb);
  v_key     text;
  v_value   jsonb;
  v_qid     uuid;
  v_now     timestamptz := now();
  v_late    boolean;
  v_score   integer;
begin
  if auth.uid() is null then
    raise exception '막힘: 로그인이 필요함';
  end if;
  select a.* into v_attempt from public.qz_attempts a
  where a.id = p_attempt_id and a.player_id = auth.uid()
  for update;
  if not found then
    raise exception '막힘: 자기 응시가 아님';
  end if;
  if v_attempt.submitted_at is not null then
    raise exception '막힘: 이미 제출함';
  end if;
  if jsonb_typeof(v_answers) <> 'object' then
    raise exception '막힘: 답안 형식이 틀림';
  end if;

  -- 답 검사: 그 응시의 문항만, 선택지 번호는 1~4
  for v_key, v_value in select e.key, e.value from jsonb_each(v_answers) as e loop
    begin
      v_qid := v_key::uuid;
    exception when invalid_text_representation then
      raise exception '막힘: 이 응시의 문항이 아님';
    end;
    if not exists (select 1 from public.qz_attempt_items i
                   where i.attempt_id = v_attempt.id and i.question_id = v_qid) then
      raise exception '막힘: 이 응시의 문항이 아님';
    end if;
    if jsonb_typeof(v_value) <> 'number' or v_value::text !~ '^[1-4]$' then
      raise exception '막힘: 선택지 번호가 틀림';
    end if;
  end loop;

  insert into public.qz_responses (attempt_id, question_id, choice)
  select v_attempt.id, e.key::uuid, (e.value::text)::smallint
  from jsonb_each(v_answers) as e;

  -- 지각: 시작부터 300초를 넘김(300초 정각은 제한 시간 안) [PRD R-ATT-5]
  v_late := v_now - v_attempt.started_at > interval '300 seconds';
  if v_late then
    v_score := 0;
  else
    select count(*) into v_score
    from public.qz_responses r
    join public.qz_questions q on q.id = r.question_id
    where r.attempt_id = v_attempt.id and r.choice = q.correct_choice;
  end if;

  update public.qz_attempts a
  set submitted_at = v_now, is_late = v_late, score = v_score
  where a.id = v_attempt.id;

  -- 문항별 정오는 돌려주지 않는다 [공고 §2.3-2]
  return jsonb_build_object('status', case when v_late then 'late' else 'submitted' end, 'score', v_score);
end;
$$;

------------------------------------------------------------------------
-- 내 답안·순위표·응시 목록 [공고 §2.2-6·8, §2.3]
------------------------------------------------------------------------
create or replace function public.qz_my_answers(p_contest_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_attempt public.qz_attempts;
  v_reveal  timestamptz;
  v_open    boolean;
  v_rows    jsonb;
begin
  if auth.uid() is null then
    raise exception '막힘: 로그인이 필요함';
  end if;
  select a.* into v_attempt from public.qz_attempts a
  where a.contest_id = p_contest_id and a.player_id = auth.uid();
  if not found then
    return null;
  end if;
  select c.ends_at + interval '5 minutes' into v_reveal from public.qz_contests c where c.id = p_contest_id;
  v_open := now() >= v_reveal;

  if v_attempt.submitted_at is null then
    v_rows := '[]'::jsonb;
  else
    select coalesce(jsonb_agg(
             jsonb_build_object(
               'question_id', i.question_id,
               'position', i.position,
               'body', q.body,
               'choices', to_jsonb(q.choices),
               'my_choice', r.choice
             ) || case when v_open then jsonb_build_object('correct_choice', q.correct_choice)
                       else '{}'::jsonb end
           order by i.position), '[]'::jsonb)
    into v_rows
    from public.qz_attempt_items i
    join public.qz_questions q on q.id = i.question_id
    left join public.qz_responses r on r.attempt_id = i.attempt_id and r.question_id = i.question_id
    where i.attempt_id = v_attempt.id;
  end if;

  return jsonb_build_object(
    'status', case when v_attempt.submitted_at is null then 'in_progress'
                   when v_attempt.is_late then 'late' else 'submitted' end,
    'score', v_attempt.score,
    'reveal_at', v_reveal,
    'revealed', v_open,
    'rows', v_rows
  );
end;
$$;

create or replace function public.qz_leaderboard(p_contest_id uuid)
returns table (rank bigint, display_name text, score integer, elapsed integer)
language sql
stable
security definer
set search_path = ''
as $$
  select rank() over (order by t.score desc, t.elapsed asc), t.display_name, t.score, t.elapsed
  from (
    select p.display_name, a.score,
           floor(extract(epoch from a.submitted_at - a.started_at))::integer as elapsed
    from public.qz_attempts a
    join public.qz_profiles p on p.user_id = a.player_id
    where a.contest_id = p_contest_id and a.submitted_at is not null and a.is_late = false
  ) t
  order by 1, t.display_name;
$$;

create or replace function public.qz_contest_attempts(p_contest_id uuid)
returns table (display_name text, status text, score integer, leave_count integer, started_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null
     or not exists (select 1 from public.qz_contests c
                    where c.id = p_contest_id and c.setter_id = auth.uid()) then
    raise exception '막힘: 자기 대회가 아님';
  end if;
  return query
    select p.display_name,
           case when a.submitted_at is null then 'in_progress'
                when a.is_late then 'late' else 'submitted' end,
           a.score, a.leave_count, a.started_at
    from public.qz_attempts a
    join public.qz_profiles p on p.user_id = a.player_id
    where a.contest_id = p_contest_id
    order by a.started_at;
end;
$$;

------------------------------------------------------------------------
-- 실행 권한: 모두 회수한 뒤 설계 3.4.2 표의 역할에만 준다
------------------------------------------------------------------------
revoke all on function public.qz_set_role(text) from public, anon, authenticated;
revoke all on function public.qz_create_contest(text, text, text) from public, anon, authenticated;
revoke all on function public.qz_update_contest(uuid, text, text, text) from public, anon, authenticated;
revoke all on function public.qz_save_source(uuid, text) from public, anon, authenticated;
revoke all on function public.qz_save_question(uuid, uuid, text, text[], integer, text, text, text, text) from public, anon, authenticated;
revoke all on function public.qz_delete_question(uuid) from public, anon, authenticated;
revoke all on function public.qz_approve_question(uuid) from public, anon, authenticated;
revoke all on function public.qz_list_contests() from public, anon, authenticated;
revoke all on function public.qz_contest_view(uuid) from public, anon, authenticated;
revoke all on function public.qz_start_attempt(uuid) from public, anon, authenticated;
revoke all on function public.qz_get_attempt(uuid) from public, anon, authenticated;
revoke all on function public.qz_record_leave(uuid) from public, anon, authenticated;
revoke all on function public.qz_submit_attempt(uuid, jsonb) from public, anon, authenticated;
revoke all on function public.qz_my_answers(uuid) from public, anon, authenticated;
revoke all on function public.qz_leaderboard(uuid) from public, anon, authenticated;
revoke all on function public.qz_contest_attempts(uuid) from public, anon, authenticated;

grant execute on function public.qz_set_role(text) to authenticated;
grant execute on function public.qz_create_contest(text, text, text) to authenticated;
grant execute on function public.qz_update_contest(uuid, text, text, text) to authenticated;
grant execute on function public.qz_save_source(uuid, text) to authenticated;
grant execute on function public.qz_save_question(uuid, uuid, text, text[], integer, text, text, text, text) to authenticated;
grant execute on function public.qz_delete_question(uuid) to authenticated;
grant execute on function public.qz_approve_question(uuid) to authenticated;
grant execute on function public.qz_list_contests() to anon, authenticated;
grant execute on function public.qz_contest_view(uuid) to anon, authenticated;
grant execute on function public.qz_start_attempt(uuid) to authenticated;
grant execute on function public.qz_get_attempt(uuid) to authenticated;
grant execute on function public.qz_record_leave(uuid) to authenticated;
grant execute on function public.qz_submit_attempt(uuid, jsonb) to authenticated;
grant execute on function public.qz_my_answers(uuid) to authenticated;
grant execute on function public.qz_leaderboard(uuid) to anon, authenticated;
grant execute on function public.qz_contest_attempts(uuid) to authenticated;
