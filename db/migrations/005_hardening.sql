-- 005: 허점 점검 1차(리뷰어 에이전트 지적, report/evidence/S-review-1.md)를 고친다.
--   1) 승인 조건·빈칸 검사의 앞뒤 공백 처리: 탭·줄바꿈·전각 공백·NBSP 등도 공백으로 본다 [보안 1·2, S-X8·S-X9]
--   2) 외부인·로그인 사용자가 qz_contests의 setter_id(사용자 번호)를 읽지 못하게 한다 [보안 5, S-X10]
--   3) 글 길이 상한 [보안 7, S-X11]
--   4) 같은 문항의 답이 두 번 오면 Postgres 원문 오류 대신 「막힘」 [보안 9, S-X12]
--   5) 시작 시각 경계: 잠금을 얻은 뒤 clock_timestamp()로 다시 판정 [보안 4]

------------------------------------------------------------------------
-- 1) 앞뒤 공백 문자를 모두 지우는 보조 함수
------------------------------------------------------------------------
-- 반각 공백뿐 아니라 탭·줄바꿈 등 [[:space:]], NBSP(U+00A0), U+1680, U+2000~U+200B,
-- 줄·문단 구분(U+2028·U+2029), U+202F, U+205F, 전각 공백(U+3000), BOM(U+FEFF)을 앞뒤에서 지운다.
create or replace function public.qz_trim(p_text text)
returns text
language sql
immutable
security definer
set search_path = ''
as $$
  select regexp_replace(
    coalesce(p_text, ''),
    '^[[:space:]   -​    　﻿]+|[[:space:]   -​    　﻿]+$',
    '',
    'g'
  );
$$;
revoke all on function public.qz_trim(text) from public, anon, authenticated;

------------------------------------------------------------------------
-- 2) qz_contests의 setter_id 숨기기
------------------------------------------------------------------------
-- 호출자가 그 대회의 출제자인지. RLS 정책 안에서 쓰므로 authenticated에 실행 권한을 준다.
-- 돌려주는 것은 「호출자 자신이 소유자인지」뿐이라 다른 사용자의 정보는 나가지 않는다.
create or replace function public.qz_is_contest_owner(p_contest_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.qz_contests c
    where c.id = p_contest_id and c.setter_id = (select auth.uid())
  );
$$;
revoke all on function public.qz_is_contest_owner(uuid) from public, anon, authenticated;
grant execute on function public.qz_is_contest_owner(uuid) to authenticated;

-- 자료·문항 정책이 qz_contests.setter_id를 직접 읽지 않고 위 함수를 쓰게 바꾼다.
drop policy if exists qz_contest_sources_select_owner on public.qz_contest_sources;
create policy qz_contest_sources_select_owner on public.qz_contest_sources
  for select to authenticated
  using (public.qz_is_contest_owner(contest_id));

drop policy if exists qz_questions_select_owner on public.qz_questions;
create policy qz_questions_select_owner on public.qz_questions
  for select to authenticated
  using (public.qz_is_contest_owner(contest_id));

-- 표 전체 읽기 권한을 거두고 setter_id를 뺀 열만 준다.
revoke select on table public.qz_contests from anon, authenticated;
grant select (id, title, starts_at, ends_at, created_at) on table public.qz_contests to anon, authenticated;

------------------------------------------------------------------------
-- 5) 시작 전 소유자 확인: 잠금을 얻은 뒤의 실제 시각으로 판정
------------------------------------------------------------------------
create or replace function public.qz_require_owner_before_start(p_contest_id uuid)
returns public.qz_contests
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_contest public.qz_contests;
begin
  select c.* into v_contest from public.qz_contests c where c.id = p_contest_id for update;
  if not found or v_contest.setter_id is distinct from auth.uid() then
    raise exception '막힘: 자기 대회가 아님';
  end if;
  -- now()는 트랜잭션이 시작된 시각이라, 잠금을 기다리는 사이 시작 시각이 지날 수 있다.
  if clock_timestamp() >= v_contest.starts_at then
    raise exception '막힘: 대회가 이미 시작됨';
  end if;
  return v_contest;
end;
$$;
revoke all on function public.qz_require_owner_before_start(uuid) from public, anon, authenticated;

------------------------------------------------------------------------
-- 대회 개최·수정: 이름의 앞뒤 공백 처리
------------------------------------------------------------------------
create or replace function public.qz_create_contest(p_title text, p_starts text, p_ends text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_title  text := public.qz_trim(p_title);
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
  v_title  text := public.qz_trim(p_title);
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
-- 자료: 빈칸 판정과 길이 상한(20,000자, /api/ai-draft와 같음)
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
  if public.qz_trim(p_text) = '' then
    raise exception '막힘: 자료가 비어 있음';
  end if;
  if char_length(p_text) > 20000 then
    raise exception '막힘: 자료는 20000자 이하여야 함';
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
    and (public.qz_trim(q.evidence) = '' or strpos(p_text, public.qz_trim(q.evidence)) = 0);
end;
$$;

------------------------------------------------------------------------
-- 문항 저장: 빈칸 판정과 길이 상한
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
  if public.qz_trim(p_body) = '' then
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
  if char_length(p_body) > 1000 then
    raise exception '막힘: 문항 본문은 1000자 이하여야 함';
  end if;
  if exists (select 1 from unnest(p_choices) as ch(t) where char_length(coalesce(ch.t, '')) > 300) then
    raise exception '막힘: 선택지는 300자 이하여야 함';
  end if;
  if char_length(coalesce(p_criterion, '')) > 2000 then
    raise exception '막힘: 판단 기준은 2000자 이하여야 함';
  end if;
  if char_length(coalesce(p_evidence, '')) > 2000 then
    raise exception '막힘: 근거 문장은 2000자 이하여야 함';
  end if;
  if char_length(coalesce(p_evidence_source, '')) > 300 then
    raise exception '막힘: 근거의 출처는 300자 이하여야 함';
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

------------------------------------------------------------------------
-- 승인: 승인 조건 4가지를 qz_trim으로 판정 [공고 §2.5-3, PRD R-APV]
------------------------------------------------------------------------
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
  v_evidence   text;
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
     and public.qz_trim(v_q.criterion) = '' then
    raise exception '막힘: 최상급 표현에는 판단 기준이 필요함';
  end if;

  -- 2. 근거 문장(앞뒤 공백 문자를 지운 것)이 자료에 글자 그대로 있어야 함
  v_evidence := public.qz_trim(v_q.evidence);
  select s.source_text into v_source from public.qz_contest_sources s where s.contest_id = v_q.contest_id;
  if v_evidence = '' or v_source is null or strpos(v_source, v_evidence) = 0 then
    raise exception '막힘: 근거 문장이 자료에 없음';
  end if;

  -- 3. 근거의 출처
  if public.qz_trim(v_q.evidence_source) = '' then
    raise exception '막힘: 근거의 출처가 없음';
  end if;

  -- 4. 선택지 4개가 비어 있지 않고(앞뒤 공백 문자를 지운 뒤) 서로 다름
  if exists (select 1 from unnest(v_q.choices) as ch(t) where public.qz_trim(ch.t) = '')
     or (select count(distinct public.qz_trim(ch.t)) from unnest(v_q.choices) as ch(t)) <> 4 then
    raise exception '막힘: 선택지가 서로 같음';
  end if;

  update public.qz_questions q set approved = true, updated_at = now() where q.id = p_question_id;
end;
$$;

------------------------------------------------------------------------
-- 5) 응시 시작: 잠금을 얻은 뒤의 실제 시각으로 진행 중인지 판정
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
  v_now     timestamptz;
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
  v_now := clock_timestamp();
  if v_now < v_contest.starts_at or v_now >= v_contest.ends_at then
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

------------------------------------------------------------------------
-- 4) 제출: 같은 문항의 답이 두 번 오면 「막힘」
------------------------------------------------------------------------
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
  v_seen    uuid[] := '{}';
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

  -- 답 검사: 그 응시의 문항만, 문항마다 1번만, 선택지 번호는 1~4
  for v_key, v_value in select e.key, e.value from jsonb_each(v_answers) as e loop
    begin
      v_qid := v_key::uuid;
    exception when invalid_text_representation then
      raise exception '막힘: 이 응시의 문항이 아님';
    end;
    if v_qid = any(v_seen) then
      raise exception '막힘: 같은 문항의 답이 두 번 있음';
    end if;
    v_seen := v_seen || v_qid;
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
