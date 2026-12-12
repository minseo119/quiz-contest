-- db/schema.sql: Supabase 프로젝트의 현재 DB 정의(테이블, 제약, 인덱스, RLS, 권한, 정책, 함수) [공고 §2.7.2, 설계 3.6]
--
-- 만든 방법: Supabase MCP(execute_sql)로 프로젝트의 시스템 카탈로그(pg_attribute, pg_constraint, pg_index,
--   pg_policies, information_schema.role_table_grants, pg_get_functiondef)를 조회해 SQL 글로 내보냈다.
--   내보낸 글을 고치지 않고 옮겼다. 다만 「테이블 권한」 절은 처음 내보낸 글이 테이블마다 grant 뒤에
--   revoke가 오는 순서(그대로 실행하면 읽기 권한까지 회수됨)여서, revoke → grant 순서로 다시 내보낸 글로 바꿨다.
-- 확인: 이 파일을 빈 로컬 Postgres 16(auth 스키마 흉내)에 적용한 뒤, 함수 22개의 정의·실행 권한과 정책 7개,
--   테이블·열 권한의 md5가 Supabase와 모두 같았고, tests/db/functions.sql이 「모든 시험 통과」로 끝났다.
-- 내보낸 때: 2026-12-13(한국 시각), db/migrations/001~005를 적용한 직후(마이그레이션 버전 20261211164645~20261212182243)
--   005에서 바뀐 것: qz_contests는 열 단위 권한(setter_id 제외), 보조 함수 qz_trim·qz_is_contest_owner 추가.
--   정책 2개가 qz_is_contest_owner를 쓰므로 「RLS 정책」 절을 함수 절 뒤로 옮겼다.
--   qz_trim의 정규식에는 NBSP·전각 공백 같은 보이지 않는 문자가 글자 그대로 들어 있다(DB에 저장된 그대로).
-- 적용 순서: 이 파일은 위에서 아래로 실행한다. 이름 앞에 public.이 없는 참조가 있으므로 search_path에 public이 있어야 한다.
--   (Supabase SQL 편집기의 기본 설정이 그렇다.) auth.users와 auth.uid()는 Supabase가 제공한다.
-- 마감 판(태그 final)에서 다시 내보내 이 파일을 갱신한다.

-- ===== 테이블·제약·인덱스 =====

create table public.qz_profiles (
  user_id uuid not null,
  display_name text not null,
  role text not null,
  created_at timestamp with time zone default now() not null,
  constraint qz_profiles_pkey PRIMARY KEY (user_id),
  constraint qz_profiles_display_name_check CHECK (((char_length(display_name) >= 1) AND (char_length(display_name) <= 40))),
  constraint qz_profiles_role_check CHECK ((role = ANY (ARRAY['setter'::text, 'player'::text]))),
  constraint qz_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
);

create table public.qz_contests (
  id uuid default gen_random_uuid() not null,
  setter_id uuid not null,
  title text not null,
  starts_at timestamp with time zone not null,
  ends_at timestamp with time zone not null,
  created_at timestamp with time zone default now() not null,
  constraint qz_contests_pkey PRIMARY KEY (id),
  constraint qz_contests_length_check CHECK ((((ends_at - starts_at) >= '00:06:00'::interval) AND ((ends_at - starts_at) <= '24:00:00'::interval))),
  constraint qz_contests_title_check CHECK (((char_length(title) >= 1) AND (char_length(title) <= 100))),
  constraint qz_contests_setter_id_fkey FOREIGN KEY (setter_id) REFERENCES qz_profiles(user_id)
);

create table public.qz_contest_sources (
  contest_id uuid not null,
  source_text text not null,
  updated_at timestamp with time zone default now() not null,
  constraint qz_contest_sources_pkey PRIMARY KEY (contest_id),
  constraint qz_contest_sources_contest_id_fkey FOREIGN KEY (contest_id) REFERENCES qz_contests(id) ON DELETE CASCADE
);

create table public.qz_questions (
  id uuid default gen_random_uuid() not null,
  contest_id uuid not null,
  body text not null,
  choices text[] not null,
  correct_choice smallint not null,
  approved boolean default false not null,
  criterion text,
  evidence text,
  evidence_source text,
  origin text not null,
  created_at timestamp with time zone default now() not null,
  updated_at timestamp with time zone default now() not null,
  constraint qz_questions_pkey PRIMARY KEY (id),
  constraint qz_questions_body_check CHECK ((char_length(body) >= 1)),
  constraint qz_questions_choices_check CHECK (((array_ndims(choices) = 1) AND (array_lower(choices, 1) = 1) AND (array_length(choices, 1) = 4))),
  constraint qz_questions_correct_choice_check CHECK (((correct_choice >= 1) AND (correct_choice <= 4))),
  constraint qz_questions_origin_check CHECK ((origin = ANY (ARRAY['manual'::text, 'ai'::text]))),
  constraint qz_questions_contest_id_fkey FOREIGN KEY (contest_id) REFERENCES qz_contests(id) ON DELETE CASCADE
);
CREATE INDEX qz_questions_contest_id_idx ON public.qz_questions USING btree (contest_id);

create table public.qz_attempts (
  id uuid default gen_random_uuid() not null,
  contest_id uuid not null,
  player_id uuid not null,
  started_at timestamp with time zone default now() not null,
  submitted_at timestamp with time zone,
  score integer,
  is_late boolean,
  leave_count integer default 0 not null,
  constraint qz_attempts_pkey PRIMARY KEY (id),
  constraint qz_attempts_contest_player_key UNIQUE (contest_id, player_id),
  constraint qz_attempts_leave_count_check CHECK ((leave_count >= 0)),
  constraint qz_attempts_score_check CHECK ((score >= 0)),
  constraint qz_attempts_submit_state_check CHECK ((((submitted_at IS NULL) = (score IS NULL)) AND ((submitted_at IS NULL) = (is_late IS NULL)))),
  constraint qz_attempts_contest_id_fkey FOREIGN KEY (contest_id) REFERENCES qz_contests(id) ON DELETE CASCADE,
  constraint qz_attempts_player_id_fkey FOREIGN KEY (player_id) REFERENCES qz_profiles(user_id)
);
CREATE INDEX qz_attempts_player_id_idx ON public.qz_attempts USING btree (player_id);

create table public.qz_attempt_items (
  attempt_id uuid not null,
  question_id uuid not null,
  "position" smallint not null,
  choice_order smallint[] not null,
  constraint qz_attempt_items_pkey PRIMARY KEY (attempt_id, question_id),
  constraint qz_attempt_items_position_key UNIQUE (attempt_id, "position"),
  constraint qz_attempt_items_choice_order_check CHECK (((array_ndims(choice_order) = 1) AND (array_length(choice_order, 1) = 4))),
  constraint qz_attempt_items_position_check CHECK (("position" >= 1)),
  constraint qz_attempt_items_attempt_id_fkey FOREIGN KEY (attempt_id) REFERENCES qz_attempts(id) ON DELETE CASCADE,
  constraint qz_attempt_items_question_id_fkey FOREIGN KEY (question_id) REFERENCES qz_questions(id) ON DELETE CASCADE
);
CREATE INDEX qz_attempt_items_question_id_idx ON public.qz_attempt_items USING btree (question_id);

create table public.qz_responses (
  attempt_id uuid not null,
  question_id uuid not null,
  choice smallint not null,
  constraint qz_responses_pkey PRIMARY KEY (attempt_id, question_id),
  constraint qz_responses_choice_check CHECK (((choice >= 1) AND (choice <= 4))),
  constraint qz_responses_attempt_id_fkey FOREIGN KEY (attempt_id) REFERENCES qz_attempts(id) ON DELETE CASCADE,
  constraint qz_responses_item_fkey FOREIGN KEY (attempt_id, question_id) REFERENCES qz_attempt_items(attempt_id, question_id) ON DELETE CASCADE,
  constraint qz_responses_question_id_fkey FOREIGN KEY (question_id) REFERENCES qz_questions(id) ON DELETE CASCADE
);
CREATE INDEX qz_responses_question_id_idx ON public.qz_responses USING btree (question_id);

-- ===== RLS =====

alter table public.qz_profiles enable row level security;
alter table public.qz_contests enable row level security;
alter table public.qz_contest_sources enable row level security;
alter table public.qz_questions enable row level security;
alter table public.qz_attempts enable row level security;
alter table public.qz_attempt_items enable row level security;
alter table public.qz_responses enable row level security;

-- ===== 테이블 권한(anon·authenticated) =====

revoke all on table public.qz_profiles from anon, authenticated;
grant select on table public.qz_profiles to authenticated;
revoke all on table public.qz_contests from anon, authenticated;
grant select (id, title, starts_at, ends_at, created_at) on table public.qz_contests to anon;
grant select (id, title, starts_at, ends_at, created_at) on table public.qz_contests to authenticated;
revoke all on table public.qz_contest_sources from anon, authenticated;
grant select on table public.qz_contest_sources to authenticated;
revoke all on table public.qz_questions from anon, authenticated;
grant select on table public.qz_questions to authenticated;
revoke all on table public.qz_attempts from anon, authenticated;
grant select on table public.qz_attempts to authenticated;
revoke all on table public.qz_attempt_items from anon, authenticated;
grant select on table public.qz_attempt_items to authenticated;
revoke all on table public.qz_responses from anon, authenticated;
grant select on table public.qz_responses to authenticated;

-- ===== DB 함수와 실행 권한 =====

CREATE OR REPLACE FUNCTION public.qz_has_superlative(p_text text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(p_text, '') ~ '(가장|최초|최고|제일|최대|최소)';
$function$
;
revoke all on function qz_has_superlative(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_parse_kst(p_text text)
 RETURNS timestamp with time zone
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_text text := btrim(coalesce(p_text, ''));
begin
  if v_text ~ '^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(:\d{2}(\.\d{1,6})?)?$' then
    return v_text::timestamp at time zone 'Asia/Seoul';
  elsif v_text ~ '^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(:\d{2}(\.\d{1,6})?)?(Z|[+-]\d{2}(:?\d{2})?)$' then
    return v_text::timestamptz;
  end if;
  raise exception '막힘: 시각 형식이 틀림';
exception
  when datetime_field_overflow or invalid_datetime_format then
    raise exception '막힘: 시각 형식이 틀림';
end;
$function$
;
revoke all on function qz_parse_kst(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_require_owner_before_start(p_contest_id uuid)
 RETURNS qz_contests
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_require_owner_before_start(uuid) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_require_role(p_role text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid  uuid := auth.uid();
  v_role text;
begin
  if v_uid is null then
    raise exception '막힘: 로그인이 필요함';
  end if;
  select p.role into v_role from public.qz_profiles p where p.user_id = v_uid;
  if v_role is null then
    raise exception '막힘: 역할을 먼저 고르세요';
  end if;
  if v_role <> p_role then
    if p_role = 'setter' then
      raise exception '막힘: 출제자만 할 수 있음';
    else
      raise exception '막힘: 응시자만 할 수 있음';
    end if;
  end if;
end;
$function$
;
revoke all on function qz_require_role(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_trim(p_text text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select regexp_replace(
    coalesce(p_text, ''),
    '^[[:space:]   -​    　﻿]+|[[:space:]   -​    　﻿]+$',
    '',
    'g'
  );
$function$
;
revoke all on function qz_trim(text) from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_approve_question(p_question_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_approve_question(uuid) from public, anon, authenticated;
grant execute on function qz_approve_question(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_contest_attempts(p_contest_id uuid)
 RETURNS TABLE(display_name text, status text, score integer, leave_count integer, started_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_contest_attempts(uuid) from public, anon, authenticated;
grant execute on function qz_contest_attempts(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_contest_view(p_contest_id uuid)
 RETURNS TABLE(id uuid, title text, starts_at timestamp with time zone, ends_at timestamp with time zone, server_now timestamp with time zone, reveal_at timestamp with time zone, status text, approved_count integer, is_owner boolean, my_attempt_status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_contest_view(uuid) from public, anon, authenticated;
grant execute on function qz_contest_view(uuid) to anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_create_contest(p_title text, p_starts text, p_ends text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_create_contest(text,text,text) from public, anon, authenticated;
grant execute on function qz_create_contest(text,text,text) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_delete_question(p_question_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_delete_question(uuid) from public, anon, authenticated;
grant execute on function qz_delete_question(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_get_attempt(p_contest_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_get_attempt(uuid) from public, anon, authenticated;
grant execute on function qz_get_attempt(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_is_contest_owner(p_contest_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1 from public.qz_contests c
    where c.id = p_contest_id and c.setter_id = (select auth.uid())
  );
$function$
;
revoke all on function qz_is_contest_owner(uuid) from public, anon, authenticated;
grant execute on function qz_is_contest_owner(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_leaderboard(p_contest_id uuid)
 RETURNS TABLE(rank bigint, display_name text, score integer, elapsed integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select rank() over (order by t.score desc, t.elapsed asc), t.display_name, t.score, t.elapsed
  from (
    select p.display_name, a.score,
           floor(extract(epoch from a.submitted_at - a.started_at))::integer as elapsed
    from public.qz_attempts a
    join public.qz_profiles p on p.user_id = a.player_id
    where a.contest_id = p_contest_id and a.submitted_at is not null and a.is_late = false
  ) t
  order by 1, t.display_name;
$function$
;
revoke all on function qz_leaderboard(uuid) from public, anon, authenticated;
grant execute on function qz_leaderboard(uuid) to anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_list_contests()
 RETURNS TABLE(id uuid, title text, starts_at timestamp with time zone, ends_at timestamp with time zone, status text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select c.id, c.title, c.starts_at, c.ends_at,
         case when now() < c.starts_at then 'before'
              when now() < c.ends_at then 'running'
              else 'ended' end
  from public.qz_contests c
  order by c.starts_at desc, c.created_at desc;
$function$
;
revoke all on function qz_list_contests() from public, anon, authenticated;
grant execute on function qz_list_contests() to anon, authenticated;

CREATE OR REPLACE FUNCTION public.qz_my_answers(p_contest_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_my_answers(uuid) from public, anon, authenticated;
grant execute on function qz_my_answers(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_record_leave(p_attempt_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_record_leave(uuid) from public, anon, authenticated;
grant execute on function qz_record_leave(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_save_question(p_contest_id uuid, p_question_id uuid, p_body text, p_choices text[], p_correct integer, p_criterion text, p_evidence text, p_evidence_source text, p_origin text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_save_question(uuid,uuid,text,text[],integer,text,text,text,text) from public, anon, authenticated;
grant execute on function qz_save_question(uuid,uuid,text,text[],integer,text,text,text,text) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_save_source(p_contest_id uuid, p_text text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_save_source(uuid,text) from public, anon, authenticated;
grant execute on function qz_save_source(uuid,text) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_set_role(p_role text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_set_role(text) from public, anon, authenticated;
grant execute on function qz_set_role(text) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_start_attempt(p_contest_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_start_attempt(uuid) from public, anon, authenticated;
grant execute on function qz_start_attempt(uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_submit_attempt(p_attempt_id uuid, p_answers jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_submit_attempt(uuid,jsonb) from public, anon, authenticated;
grant execute on function qz_submit_attempt(uuid,jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.qz_update_contest(p_id uuid, p_title text, p_starts text, p_ends text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;
revoke all on function qz_update_contest(uuid,text,text,text) from public, anon, authenticated;
grant execute on function qz_update_contest(uuid,text,text,text) to authenticated;

-- ===== RLS 정책 (qz_is_contest_owner를 쓰므로 함수 뒤에 둔다) =====

create policy qz_profiles_select_own on public.qz_profiles
  as permissive for select to authenticated
  using ((user_id = ( SELECT auth.uid() AS uid)));

create policy qz_contests_select_all on public.qz_contests
  as permissive for select to anon, authenticated
  using (true);

create policy qz_contest_sources_select_owner on public.qz_contest_sources
  as permissive for select to authenticated
  using (qz_is_contest_owner(contest_id));

create policy qz_questions_select_owner on public.qz_questions
  as permissive for select to authenticated
  using (qz_is_contest_owner(contest_id));

create policy qz_attempts_select_own on public.qz_attempts
  as permissive for select to authenticated
  using ((player_id = ( SELECT auth.uid() AS uid)));

create policy qz_attempt_items_select_own on public.qz_attempt_items
  as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM qz_attempts a
  WHERE ((a.id = qz_attempt_items.attempt_id) AND (a.player_id = ( SELECT auth.uid() AS uid))))));

create policy qz_responses_select_own on public.qz_responses
  as permissive for select to authenticated
  using ((EXISTS ( SELECT 1
   FROM qz_attempts a
  WHERE ((a.id = qz_responses.attempt_id) AND (a.player_id = ( SELECT auth.uid() AS uid))))));
