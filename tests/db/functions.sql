-- T5: DB 함수 단위 시험 [PLAN T5, TEST-PLAN 4장]
-- Supabase MCP의 execute_sql(관리자 권한)로 파일 전체를 한 번에 실행한다.
-- 시험용 사용자와 대회를 만들고, 끝에서 ROLLBACK 하므로 DB에 아무것도 남지 않는다.
-- 실패하면 「실패: …」 오류로 멈춘다. 통과한 항목은 NOTICE 「통과: …」로 나온다.
-- 시험 데이터에 실제 사람의 이름·학번을 쓰지 않는다(CLAUDE.md 규칙 5).

begin;

create temp table t_ids (k text primary key, v uuid);
grant select on t_ids to public;

-- 호출자 바꾸기(auth.uid()가 읽는 JWT 클레임을 이 트랜잭션에만 넣음). NULL이면 비로그인.
create function pg_temp.as_user(p_key text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    case when p_key is null then ''
         else json_build_object('sub', (select v from t_ids where k = p_key), 'role', 'authenticated')::text end,
    true);
end $$;

create function pg_temp.id(p_key text) returns uuid language sql as $$ select v from t_ids where k = p_key $$;

create function pg_temp.ok(p_cond boolean, p_label text) returns void language plpgsql as $$
begin
  if p_cond is not true then raise exception '실패: %', p_label; end if;
  raise notice '통과: %', p_label;
end $$;

-- p_sql이 p_msg로 시작하는 오류로 막히는지 본다(막힌 문장의 효과는 되돌려짐)
create function pg_temp.blocked(p_sql text, p_msg text, p_label text) returns void language plpgsql as $$
begin
  execute p_sql;
  raise exception '실패: 막히지 않음: %', p_label;
exception when others then
  if sqlerrm like '실패:%' then raise; end if;
  if sqlerrm not like p_msg || '%' then
    raise exception '실패: % (기대 「%」, 실제 「%」)', p_label, p_msg, sqlerrm;
  end if;
  raise notice '통과: % → %', p_label, sqlerrm;
end $$;

-- 시험용 사용자 7명(가상의 이름)
insert into t_ids values
  ('s1', gen_random_uuid()), ('s2', gen_random_uuid()),
  ('p1', gen_random_uuid()), ('p2', gen_random_uuid()), ('p3', gen_random_uuid()), ('p4', gen_random_uuid()),
  ('u0', gen_random_uuid());
insert into auth.users (id, email, raw_user_meta_data)
select v, k || '@example.invalid',
       case k when 'u0' then '{"user_name":"시험깃허브"}'::jsonb
              else jsonb_build_object('full_name', '시험 ' || k) end
from t_ids;

------------------------------------------------------------------------
-- 보조 함수
------------------------------------------------------------------------
select pg_temp.ok(public.qz_parse_kst('2026-12-15T09:00') = '2026-12-15 00:00:00+00', 'qz_parse_kst 시간대 없음 → 한국 시각');
select pg_temp.ok(public.qz_parse_kst('2026-12-15T09:00:00+09:00') = '2026-12-15 00:00:00+00', 'qz_parse_kst +09:00');
select pg_temp.blocked($$select public.qz_parse_kst('abc')$$, '막힘: 시각 형식이 틀림', 'qz_parse_kst 형식 틀림');
select pg_temp.blocked($$select public.qz_parse_kst('2026-13-40T09:00')$$, '막힘: 시각 형식이 틀림', 'qz_parse_kst 없는 날짜');
select pg_temp.ok(public.qz_has_superlative('가장 큰 것은?') and not public.qz_has_superlative('큰 것은?'), 'qz_has_superlative');

------------------------------------------------------------------------
-- 역할 선택 [R-ROLE]
------------------------------------------------------------------------
select pg_temp.as_user(null);
select pg_temp.blocked($$select public.qz_set_role('setter')$$, '막힘: 로그인이 필요함', '비로그인 역할 선택');
select pg_temp.as_user('u0');
select pg_temp.blocked($$select public.qz_set_role('admin')$$, '막힘: 역할은', '없는 역할');
select pg_temp.blocked($$select public.qz_create_contest('x', '2099-01-01T09:00', '2099-01-01T10:00')$$, '막힘: 역할을 먼저 고르세요', '역할 없이 대회 개최');
select public.qz_set_role('player');
select pg_temp.ok((select display_name = '시험깃허브' and role = 'player' from public.qz_profiles where user_id = pg_temp.id('u0')), '역할 저장, 표시 이름은 user_name(이메일 아님)');
select pg_temp.blocked($$select public.qz_set_role('setter')$$, '막힘: 역할은 바꿀 수 없음', '역할 바꾸기');

select pg_temp.as_user('s1'); select public.qz_set_role('setter');
select pg_temp.as_user('s2'); select public.qz_set_role('setter');
select pg_temp.as_user('p1'); select public.qz_set_role('player');
select pg_temp.as_user('p2'); select public.qz_set_role('player');
select pg_temp.as_user('p3'); select public.qz_set_role('player');
select pg_temp.as_user('p4'); select public.qz_set_role('player');

------------------------------------------------------------------------
-- 대회 개최 [공고 §2.2-1·3]
------------------------------------------------------------------------
select pg_temp.as_user('p1');
select pg_temp.blocked($$select public.qz_create_contest('응시자 대회', '2099-01-01T09:00', '2099-01-01T10:00')$$, '막힘: 출제자만 할 수 있음', '응시자가 대회 개최');
select pg_temp.as_user('s1');
select pg_temp.blocked($$select public.qz_create_contest('과거', '2020-01-01T09:00', '2020-01-01T10:00')$$, '막힘: 시작 시각은 지금 이후여야 함', '시작 시각이 과거');
select pg_temp.blocked($$select public.qz_create_contest('5분', '2099-01-01T09:00', '2099-01-01T09:05')$$, '막힘: 대회 길이는', '길이 5분');
select pg_temp.blocked($$select public.qz_create_contest('24시간1분', '2099-01-01T09:00', '2099-01-02T09:01')$$, '막힘: 대회 길이는', '길이 24시간 1분');
select pg_temp.blocked($$select public.qz_create_contest('', '2099-01-01T09:00', '2099-01-01T10:00')$$, '막힘: 대회 이름은', '빈 대회 이름');
insert into t_ids select 'c1', public.qz_create_contest('시험-대회1', '2099-01-01T09:00', '2099-01-01T09:06');
select pg_temp.ok((select starts_at = '2099-01-01 00:00:00+00' and ends_at - starts_at = interval '6 minutes'
                   from public.qz_contests where id = pg_temp.id('c1')), '길이 6분 대회 저장, 시작 시각은 한국 시각으로 읽음');
select public.qz_update_contest(pg_temp.id('c1'), '시험-대회1', '2099-01-01T09:00', '2099-01-01T10:00');
select pg_temp.as_user('s2');
select pg_temp.blocked(format($$select public.qz_update_contest(%L, 'x', '2099-01-01T09:00', '2099-01-01T10:00')$$, pg_temp.id('c1')), '막힘: 자기 대회가 아님', '남의 대회 수정');
select pg_temp.blocked(format($$select public.qz_save_source(%L, '자료')$$, pg_temp.id('c1')), '막힘: 자기 대회가 아님', '남의 대회 자료 저장');
insert into t_ids select 'c2', public.qz_create_contest('시험-대회2', '2099-01-01T09:00', '2099-01-01T10:00');

------------------------------------------------------------------------
-- 자료·문항·승인 [공고 §2.2-2, §2.5-3]
------------------------------------------------------------------------
select pg_temp.as_user('s1');
select public.qz_save_source(pg_temp.id('c1'), E'바다는 짜다.\n하늘은 파랗다. 산은 높다.\n가장 긴 강은 이 자료에서 A강이다.\n숲은 푸르다.\n눈은 희다.');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, '본문', array['a','b','c'], 1, null, null, null, 'manual')$$, pg_temp.id('c1')), '막힘: 선택지는 4개여야 함', '선택지 3개');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, '본문', array['a','b','c','d'], 5, null, null, null, 'manual')$$, pg_temp.id('c1')), '막힘: 정답은', '정답 5번');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, '  ', array['a','b','c','d'], 1, null, null, null, 'manual')$$, pg_temp.id('c1')), '막힘: 문항 본문이 비어 있음', '빈 본문');

-- 승인 조건을 하나씩 어긴 초안
insert into t_ids select 'q_sup', public.qz_save_question(pg_temp.id('c1'), null, '가장 긴 강은?', array['A강','B강','C강','D강'], 1, '', '가장 긴 강은 이 자료에서 A강이다.', '시험 자료', 'manual');
insert into t_ids select 'q_ev', public.qz_save_question(pg_temp.id('c1'), null, '바다의 맛은?', array['짜다','달다','쓰다','시다'], 1, null, '바다는 아주 짜다.', '시험 자료', 'manual');
insert into t_ids select 'q_src', public.qz_save_question(pg_temp.id('c1'), null, '바다의 맛은?', array['짜다','달다','쓰다','시다'], 1, null, '바다는 짜다.', ' ', 'manual');
insert into t_ids select 'q_dup', public.qz_save_question(pg_temp.id('c1'), null, '바다의 맛은?', array['짜다','짜다 ','쓰다','시다'], 1, null, '바다는 짜다.', '시험 자료', 'ai');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('q_sup')), '막힘: 최상급 표현에는 판단 기준이 필요함', '승인 조건1 최상급·판단 기준 없음');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('q_ev')), '막힘: 근거 문장이 자료에 없음', '승인 조건2 근거가 자료에 없음');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('q_src')), '막힘: 근거의 출처가 없음', '승인 조건3 출처 없음');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('q_dup')), '막힘: 선택지가 서로 같음', '승인 조건4 선택지 같음(앞뒤 공백 무시)');

-- 판단 기준을 채우면 승인된다
select public.qz_save_question(pg_temp.id('c1'), pg_temp.id('q_sup'), '가장 긴 강은?', array['A강','B강','C강','D강'], 1, '이 자료에 적힌 길이 기준', '가장 긴 강은 이 자료에서 A강이다.', '시험 자료', 'manual');
select public.qz_approve_question(pg_temp.id('q_sup'));
select pg_temp.ok((select approved from public.qz_questions where id = pg_temp.id('q_sup')), '조건을 모두 지킨 초안 승인');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('q_sup')), '막힘: 이미 승인된 문항임', '두 번 승인');

-- 승인한 문항을 고치면 초안으로 돌아간다
select public.qz_save_question(pg_temp.id('c1'), pg_temp.id('q_sup'), '가장 긴 강은?', array['A강','B강','C강','E강'], 1, '이 자료에 적힌 길이 기준', '가장 긴 강은 이 자료에서 A강이다.', '시험 자료', 'manual');
select pg_temp.ok((select not approved from public.qz_questions where id = pg_temp.id('q_sup')), '승인한 문항을 고치면 초안으로');

-- 출제자2가 자기 대회 ID와 출제자1의 문항 ID를 함께 보냄(S-W4)
select pg_temp.as_user('s2');
select pg_temp.blocked(format($$select public.qz_save_question(%L, %L, 'x', array['a','b','c','d'], 1, null, null, null, 'manual')$$, pg_temp.id('c2'), pg_temp.id('q_sup')), '막힘: 이 대회의 문항이 아님', '남의 문항 ID로 수정(S-W4)');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('q_sup')), '막힘: 자기 대회가 아님', '남의 문항 승인(S-W3)');
select pg_temp.blocked(format($$select public.qz_delete_question(%L)$$, pg_temp.id('q_sup')), '막힘: 자기 대회가 아님', '남의 문항 삭제(S-W3)');

-- 승인된 문항 4개(응시 시작 조건 5개 미만)
select pg_temp.as_user('s1');
select public.qz_approve_question(pg_temp.id('q_sup'));
select public.qz_delete_question(pg_temp.id('q_ev'));
select public.qz_delete_question(pg_temp.id('q_src'));
select public.qz_delete_question(pg_temp.id('q_dup'));
insert into t_ids select 'q' || n, public.qz_save_question(pg_temp.id('c1'), null, s || '의 성질은?', array[a, '맵다', '쓰다', '시다'], 1, null, e, '시험 자료', 'manual')
from (values (2, '바다', '짜다', '바다는 짜다.'), (3, '하늘', '파랗다', '하늘은 파랗다.'), (4, '산', '높다', '산은 높다.'), (5, '숲', '푸르다', '숲은 푸르다.'))
  as v(n, s, a, e);
select public.qz_approve_question(pg_temp.id('q2'));
select public.qz_approve_question(pg_temp.id('q3'));
select public.qz_approve_question(pg_temp.id('q4'));

-- 자료를 바꿔 근거가 사라지면 승인이 풀린다
select public.qz_save_source(pg_temp.id('c1'), E'바다는 짜다.\n산은 높다.\n가장 긴 강은 이 자료에서 A강이다.\n숲은 푸르다.\n눈은 희다.');
select pg_temp.ok((select not approved from public.qz_questions where id = pg_temp.id('q3')), '근거가 사라진 승인 문항은 초안으로');
select public.qz_save_source(pg_temp.id('c1'), E'바다는 짜다.\n하늘은 파랗다. 산은 높다.\n가장 긴 강은 이 자료에서 A강이다.\n숲은 푸르다.\n눈은 희다.');
select public.qz_approve_question(pg_temp.id('q3'));

------------------------------------------------------------------------
-- 응시 [공고 §2.2-3·4·7]
------------------------------------------------------------------------
select pg_temp.as_user('p1');
select pg_temp.blocked(format($$select public.qz_start_attempt(%L)$$, pg_temp.id('c1')), '막힘: 진행 중인 대회가 아님', '시작 전 응시');

-- 시험 준비(관리자): 대회를 이미 시작한 상태로 만든다 [TEST-PLAN 1.3]
update public.qz_contests set starts_at = now() - interval '1 minute', ends_at = now() + interval '30 minutes' where id = pg_temp.id('c1');
select pg_temp.blocked(format($$select public.qz_start_attempt(%L)$$, pg_temp.id('c1')), '막힘: 승인된 문항이 5~20개가 아님', '승인 문항 4개로 응시');

-- 시작 뒤에는 출제자도 못 바꿈
select pg_temp.as_user('s1');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('q5')), '막힘: 대회가 이미 시작됨', '시작 뒤 승인');
select pg_temp.blocked(format($$select public.qz_save_source(%L, 'x')$$, pg_temp.id('c1')), '막힘: 대회가 이미 시작됨', '시작 뒤 자료 수정');
select pg_temp.blocked(format($$select public.qz_delete_question(%L)$$, pg_temp.id('q2')), '막힘: 대회가 이미 시작됨', '시작 뒤 문항 삭제');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, 'x', array['a','b','c','d'], 1, null, null, null, 'manual')$$, pg_temp.id('c1')), '막힘: 대회가 이미 시작됨', '시작 뒤 문항 추가');
select pg_temp.blocked(format($$select public.qz_update_contest(%L, 'x', '2099-01-01T09:00', '2099-01-01T10:00')$$, pg_temp.id('c1')), '막힘: 대회가 이미 시작됨', '시작 뒤 시각 수정');

-- 시험 준비(관리자): 5번째 문항 승인
update public.qz_questions set approved = true where id = pg_temp.id('q5');

select pg_temp.as_user('s2');
select pg_temp.blocked(format($$select public.qz_start_attempt(%L)$$, pg_temp.id('c1')), '막힘: 응시자만 할 수 있음', '출제자가 응시');
select pg_temp.as_user(null);
select pg_temp.blocked(format($$select public.qz_start_attempt(%L)$$, pg_temp.id('c1')), '막힘: 로그인이 필요함', '비로그인 응시');

select pg_temp.as_user('p1');
insert into t_ids select 'a1', public.qz_start_attempt(pg_temp.id('c1'));
select pg_temp.blocked(format($$select public.qz_start_attempt(%L)$$, pg_temp.id('c1')), '막힘: 이미 응시함', '두 번째 응시');
select pg_temp.ok((select count(*) = 5 and count(distinct position) = 5 and min(position) = 1 and max(position) = 5
                   from public.qz_attempt_items where attempt_id = pg_temp.id('a1')), '승인 문항 5개가 순서 1~5로 들어감');
select pg_temp.ok((select bool_and((select array_agg(x order by x) from unnest(choice_order) x) = '{1,2,3,4}'::smallint[])
                   from public.qz_attempt_items where attempt_id = pg_temp.id('a1')), '선택지 순서는 1~4의 순열');

-- 문항별로 따로 섞이는지: 응시 20번의 선택지 순서가 모두 같지 않아야 함(같을 확률은 무시할 만큼 작음)
do $$
declare v_distinct int;
begin
  create temp table t_orders (ord smallint[]);
  for i in 1..20 loop
    insert into t_orders
    select o.ord from public.qz_questions q
    cross join lateral (select array_agg(n::smallint order by random()) as ord
                        from generate_series(1, 4) as g(n) where q.id is not null) o
    where q.contest_id = pg_temp.id('c1') and q.approved;
  end loop;
  select count(distinct ord) into v_distinct from t_orders;
  perform pg_temp.ok(v_distinct > 1, format('선택지 섞기가 문항마다 다름(서로 다른 순서 %s개)', v_distinct));
end $$;

-- 응시 화면 자료에 정답·판단 기준·근거·출처가 없음
select pg_temp.ok((select public.qz_get_attempt(pg_temp.id('c1'))::text !~ '(correct|criterion|evidence|source)'), 'qz_get_attempt에 정답·근거 없음');
select pg_temp.ok((select jsonb_array_length(public.qz_get_attempt(pg_temp.id('c1')) -> 'questions') = 5), 'qz_get_attempt 문항 5개');

-- 화면 이탈 기록 [공고 §2.2-8]
select pg_temp.ok(public.qz_record_leave(pg_temp.id('a1')) = 1, '이탈 1회');
select pg_temp.ok(public.qz_record_leave(pg_temp.id('a1')) = 2, '이탈 2회');
select pg_temp.as_user('p2');
select pg_temp.blocked(format($$select public.qz_record_leave(%L)$$, pg_temp.id('a1')), '막힘: 기록할 수 있는 응시가 아님', '남의 응시 이탈 기록(S-W5)');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, '{}')$$, pg_temp.id('a1')), '막힘: 자기 응시가 아님', '남의 응시 제출(S-W5)');
select pg_temp.ok(public.qz_get_attempt(pg_temp.id('c1')) is null, '응시하지 않은 대회의 qz_get_attempt는 빈 결과(S-R10)');
select pg_temp.ok(public.qz_my_answers(pg_temp.id('c1')) is null, '응시하지 않은 대회의 qz_my_answers는 빈 결과(S-R10)');

------------------------------------------------------------------------
-- 제출 [공고 §2.2-4·5·6]
------------------------------------------------------------------------
select pg_temp.as_user('p1');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, jsonb_build_object(%L, 1))$$, pg_temp.id('a1'), gen_random_uuid()), '막힘: 이 응시의 문항이 아님', '응시에 없는 문항 ID(S-W6)');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, '{"not-a-uuid": 1}')$$, pg_temp.id('a1')), '막힘: 이 응시의 문항이 아님', 'uuid가 아닌 키');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, jsonb_build_object(%L, 5))$$, pg_temp.id('a1'), pg_temp.id('q2')), '막힘: 선택지 번호가 틀림', '선택지 5번(S-W7)');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, jsonb_build_object(%L, 0))$$, pg_temp.id('a1'), pg_temp.id('q2')), '막힘: 선택지 번호가 틀림', '선택지 0번(S-W7)');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, jsonb_build_object(%L, '1'))$$, pg_temp.id('a1'), pg_temp.id('q2')), '막힘: 선택지 번호가 틀림', '선택지 문자열(S-W7)');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, jsonb_build_object(%L, 1.5))$$, pg_temp.id('a1'), pg_temp.id('q2')), '막힘: 선택지 번호가 틀림', '선택지 1.5');

-- 정답 1번인 문항 5개 가운데 3개를 맞히고 1개를 틀리고 1개는 답하지 않음 → 3점
select pg_temp.ok((select (public.qz_submit_attempt(pg_temp.id('a1'),
         jsonb_build_object(pg_temp.id('q_sup'), 1, pg_temp.id('q2'), 1, pg_temp.id('q3'), 1, pg_temp.id('q4'), 2))
       ) = '{"score": 3, "status": "submitted"}'::jsonb), '제출: 3점, 문항별 정오는 돌려주지 않음');
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, '{}')$$, pg_temp.id('a1')), '막힘: 이미 제출함', '다시 제출');
select pg_temp.blocked(format($$select public.qz_record_leave(%L)$$, pg_temp.id('a1')), '막힘: 기록할 수 있는 응시가 아님', '제출 뒤 이탈 기록');

-- 정답 공개 전 내 답안: 점수는 있고 정답은 없음 [공고 §2.3-1·2]
select pg_temp.ok((select (r ->> 'score')::int = 3 and r::text !~ 'correct' and jsonb_array_length(r -> 'rows') = 5
                   from public.qz_my_answers(pg_temp.id('c1')) r), '정답 공개 전 내 답안에 정답 없음(R-S2)');

-- 지각: 시작한 지 301초 뒤 제출 → 0점, 「late」 [공고 §2.2-5]
select pg_temp.as_user('p2');
insert into t_ids select 'a2', public.qz_start_attempt(pg_temp.id('c1'));
update public.qz_attempts set started_at = now() - interval '301 seconds' where id = pg_temp.id('a2');
select pg_temp.ok(jsonb_array_length(public.qz_get_attempt(pg_temp.id('c1')) -> 'questions') = 5, '제한 시간 뒤에도 미제출이면 문항이 남아 있음');
select pg_temp.ok((select public.qz_submit_attempt(pg_temp.id('a2'),
         jsonb_build_object(pg_temp.id('q2'), 1, pg_temp.id('q3'), 1)) = '{"score": 0, "status": "late"}'::jsonb), '지각 제출: 0점, late');

-- 순위표 동점: p1과 p3가 같은 점수·같은 걸린 초, p4는 더 낮음 → 1, 1, 3 [공고 §2.3-4]
select pg_temp.as_user('p3');
insert into t_ids select 'a3', public.qz_start_attempt(pg_temp.id('c1'));
select public.qz_submit_attempt(pg_temp.id('a3'), jsonb_build_object(pg_temp.id('q_sup'), 1, pg_temp.id('q2'), 1, pg_temp.id('q3'), 1));
select pg_temp.as_user('p4');
insert into t_ids select 'a4', public.qz_start_attempt(pg_temp.id('c1'));
select public.qz_submit_attempt(pg_temp.id('a4'), jsonb_build_object(pg_temp.id('q_sup'), 1));
-- 시험 준비(관리자): 걸린 시간을 정한다(p1·p3 100.9초 → 100초, p4 50초)
update public.qz_attempts set started_at = submitted_at - interval '100.9 seconds' where id in (pg_temp.id('a1'), pg_temp.id('a3'));
update public.qz_attempts set started_at = submitted_at - interval '50 seconds' where id = pg_temp.id('a4');

select pg_temp.as_user(null);
select pg_temp.ok((select array_agg(rank order by rank, display_name) = '{1,1,3}'
                   from public.qz_leaderboard(pg_temp.id('c1'))), '순위표 1, 1, 3, 지각 제외');
select pg_temp.ok((select bool_and(elapsed = 100) from public.qz_leaderboard(pg_temp.id('c1')) where rank = 1), '걸린 시간은 초 단위로 버림');
select pg_temp.ok((select count(*) = 1 from public.qz_list_contests() where id = pg_temp.id('c1') and status = 'running'), '외부인 대회 목록');

-- 응시 목록(출제자만) [공고 §2.2-8]
select pg_temp.as_user('p1');
select pg_temp.blocked(format($$select * from public.qz_contest_attempts(%L)$$, pg_temp.id('c1')), '막힘: 자기 대회가 아님', '응시자가 응시 목록(S-R8)');
select pg_temp.as_user('s2');
select pg_temp.blocked(format($$select * from public.qz_contest_attempts(%L)$$, pg_temp.id('c1')), '막힘: 자기 대회가 아님', '남의 대회 응시 목록(S-R9)');
select pg_temp.as_user('s1');
select pg_temp.ok((select count(*) = 4 and max(leave_count) = 2 from public.qz_contest_attempts(pg_temp.id('c1'))), '출제자 응시 목록에 이탈 횟수');

-- 정답 공개 뒤 내 답안(시험 준비: 종료 시각을 6분 전으로 옮김)
update public.qz_contests set starts_at = now() - interval '20 minutes', ends_at = now() - interval '6 minutes' where id = pg_temp.id('c1');
select pg_temp.as_user('p1');
select pg_temp.ok((select (r ->> 'revealed')::boolean and r::text ~ 'correct_choice'
                   from public.qz_my_answers(pg_temp.id('c1')) r), '정답 공개 뒤 내 답안에 정답(R-S3)');

------------------------------------------------------------------------
-- 권한과 RLS: anon·authenticated 역할로 직접 [TEST-PLAN 5장]
------------------------------------------------------------------------
set local role anon;
select pg_temp.as_user(null);
select pg_temp.blocked('select count(*) from public.qz_profiles', 'permission denied', '외부인 qz_profiles 읽기(S-R2)');
select pg_temp.blocked('select count(*) from public.qz_questions', 'permission denied', '외부인 qz_questions 읽기');
select pg_temp.blocked($$select public.qz_parse_kst('2026-12-15T09:00')$$, 'permission denied', '외부인 보조 함수 직접 호출(S-W12)');
select pg_temp.blocked(format($$select public.qz_get_attempt(%L)$$, pg_temp.id('c1')), 'permission denied', '외부인 qz_get_attempt(S-R11)');
select pg_temp.blocked(format($$select * from public.qz_contest_attempts(%L)$$, pg_temp.id('c1')), 'permission denied', '외부인 qz_contest_attempts(S-R11)');
select pg_temp.ok((select count(*) >= 1 from public.qz_contests), '외부인 qz_contests 읽기');
select pg_temp.ok((select count(*) = 3 from public.qz_leaderboard(pg_temp.id('c1'))), '외부인 순위표');
reset role;

set local role authenticated;
select pg_temp.as_user('p2');
select pg_temp.ok((select count(*) = 1 from public.qz_profiles), '응시자2 qz_profiles는 자기 행만(S-R1)');
select pg_temp.ok((select count(*) = 0 from public.qz_questions), '응시자 qz_questions는 빈 결과(S-R3)');
select pg_temp.ok((select count(*) = 0 from public.qz_contest_sources), '응시자 qz_contest_sources는 빈 결과(S-R5)');
select pg_temp.ok((select count(*) = 1 from public.qz_attempts), '응시자2 qz_attempts는 자기 응시만(S-R6)');
select pg_temp.ok((select count(*) = 0 from public.qz_responses where attempt_id = pg_temp.id('a1')), '남의 응시 qz_responses는 빈 결과(S-R7)');
select pg_temp.ok((select count(*) = 2 from public.qz_responses), '응시자2 qz_responses는 자기 답 2개만(S-R6)');
select pg_temp.blocked(format($$insert into public.qz_attempts (contest_id, player_id) values (%L, %L)$$, pg_temp.id('c2'), pg_temp.id('p1')), 'permission denied', '응시 직접 넣기(S-W8)');
select pg_temp.blocked(format($$update public.qz_attempts set is_late = false where id = %L$$, pg_temp.id('a2')), 'permission denied', '지각 지우기(S-W10)');
select pg_temp.blocked(format($$update public.qz_attempts set started_at = now() where id = %L$$, pg_temp.id('a2')), 'permission denied', '시작 시각 바꾸기(S-W9)');
select pg_temp.blocked(format($$update public.qz_profiles set display_name = 'x' where user_id = %L$$, pg_temp.id('p1')), 'permission denied', '남의 프로필 바꾸기(S-W1)');
select pg_temp.blocked('delete from public.qz_questions', 'permission denied', '문항 지우기(S-W11)');
select pg_temp.blocked($$select public.qz_has_superlative('가장')$$, 'permission denied', '로그인 사용자 보조 함수 직접 호출(S-W12)');
select pg_temp.as_user('s2');
select pg_temp.ok((select count(*) = 0 from public.qz_questions where contest_id = pg_temp.id('c1')), '출제자2가 출제자1 대회 문항 읽기는 빈 결과(S-R4)');
select pg_temp.as_user('s1');
select pg_temp.ok((select count(*) = 5 from public.qz_questions where contest_id = pg_temp.id('c1')), '출제자1은 자기 대회 문항을 읽음');
select pg_temp.ok((select count(*) = 1 from public.qz_contest_sources), '출제자1은 자기 대회 자료를 읽음');
reset role;

------------------------------------------------------------------------
-- 허점 점검 1차의 고침 시험(005) [TEST-PLAN S-X8~S-X12, report/evidence/S-review-1.md]
------------------------------------------------------------------------
-- 시작 전 대회 c3(출제자1)
select pg_temp.as_user('s1');
insert into t_ids select 'c3', public.qz_create_contest('시험 대회 C3', to_char((now() + interval '1 day') at time zone 'Asia/Seoul', 'YYYY-MM-DD"T"HH24:MI'), to_char((now() + interval '1 day 1 hour') at time zone 'Asia/Seoul', 'YYYY-MM-DD"T"HH24:MI'));
select public.qz_save_source(pg_temp.id('c3'), E'한라산은 남한에서 가장 높은 산이다.\n높이는 1947미터이다.');

-- S-X8: 공백이 아닌 빈칸 문자로 승인 조건 우회 → 모두 막힘
insert into t_ids select 'x_crit_tab', public.qz_save_question(pg_temp.id('c3'), null, '가장 높은 산은?', array['한라산','지리산','설악산','덕유산'], 1, E'\t', '높이는 1947미터이다.', '출처', 'manual');
insert into t_ids select 'x_crit_ideo', public.qz_save_question(pg_temp.id('c3'), null, '가장 높은 산은?', array['한라산','지리산','설악산','덕유산'], 1, '　', '높이는 1947미터이다.', '출처', 'manual');
insert into t_ids select 'x_src_tab', public.qz_save_question(pg_temp.id('c3'), null, '한라산 높이는?', array['1947미터','1708미터','1915미터','2744미터'], 1, null, '높이는 1947미터이다.', E'\t', 'manual');
insert into t_ids select 'x_ev_nl', public.qz_save_question(pg_temp.id('c3'), null, '한라산 높이는?', array['1947미터','1708미터','1915미터','2744미터'], 1, null, E'\n', '출처', 'manual');
insert into t_ids select 'x_ch_tab', public.qz_save_question(pg_temp.id('c3'), null, '한라산 높이는?', array['1947미터',E'1947미터\t','1915미터','2744미터'], 1, null, '높이는 1947미터이다.', '출처', 'manual');
insert into t_ids select 'x_ch_ideo', public.qz_save_question(pg_temp.id('c3'), null, '한라산 높이는?', array['1947미터','　','1915미터','2744미터'], 1, null, '높이는 1947미터이다.', '출처', 'manual');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('x_crit_tab')), '막힘: 최상급 표현에는 판단 기준이 필요함', 'S-X8 판단 기준 = 탭');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('x_crit_ideo')), '막힘: 최상급 표현에는 판단 기준이 필요함', 'S-X8 판단 기준 = 전각 공백');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('x_src_tab')), '막힘: 근거의 출처가 없음', 'S-X8 근거의 출처 = 탭');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('x_ev_nl')), '막힘: 근거 문장이 자료에 없음', 'S-X8 근거 문장 = 줄바꿈 한 글자');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('x_ch_tab')), '막힘: 선택지가 서로 같음', 'S-X8 선택지 「A」와 「A+탭」');
select pg_temp.blocked(format($$select public.qz_approve_question(%L)$$, pg_temp.id('x_ch_ideo')), '막힘: 선택지가 서로 같음', 'S-X8 선택지 하나 = 전각 공백');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, E'\t　\n', array['a','b','c','d'], 1, null, null, null, 'manual')$$, pg_temp.id('c3')), '막힘: 문항 본문이 비어 있음', '본문 = 탭·전각 공백·줄바꿈');
select pg_temp.blocked(format($$select public.qz_save_source(%L, E'\n　\t')$$, pg_temp.id('c3')), '막힘: 자료가 비어 있음', '자료 = 줄바꿈·전각 공백·탭');

-- S-X9: 자료에 있는 문장을 앞뒤 줄바꿈·전각 공백과 함께 근거로 → 승인됨. 정상 문항도 승인됨
insert into t_ids select 'x_ev_wrap', public.qz_save_question(pg_temp.id('c3'), null, '한라산 높이는?', array['1947미터','1708미터','1915미터','2744미터'], 1, null, E'\n높이는 1947미터이다.\n', '출처', 'manual');
insert into t_ids select 'x_ev_ideo', public.qz_save_question(pg_temp.id('c3'), null, '한라산 높이(미터)는?', array['1947','1708','1915','2744'], 1, null, E'　높이는 1947미터이다.\t', '출처', 'manual');
insert into t_ids select 'x_ok', public.qz_save_question(pg_temp.id('c3'), null, '남한에서 가장 높은 산은?', array['한라산','지리산','설악산','덕유산'], 1, '해발 높이, 이 자료 기준', '한라산은 남한에서 가장 높은 산이다.', '시험 자료', 'manual');
select public.qz_approve_question(pg_temp.id('x_ev_wrap'));
select public.qz_approve_question(pg_temp.id('x_ev_ideo'));
select public.qz_approve_question(pg_temp.id('x_ok'));
select pg_temp.ok((select count(*) = 3 from public.qz_questions where id in (pg_temp.id('x_ev_wrap'), pg_temp.id('x_ev_ideo'), pg_temp.id('x_ok')) and approved), 'S-X9 앞뒤 줄바꿈·전각 공백 근거와 정상 문항은 승인됨');
-- 자료를 다시 저장해도(근거는 그대로 있음) 승인이 유지된다
select public.qz_save_source(pg_temp.id('c3'), E'한라산은 남한에서 가장 높은 산이다.\n높이는 1947미터이다.');
select pg_temp.ok((select approved from public.qz_questions where id = pg_temp.id('x_ev_wrap')), '자료 재저장 뒤 앞뒤 줄바꿈 근거 문항의 승인 유지');

-- S-X11: 길이 상한
select pg_temp.blocked(format($$select public.qz_save_source(%L, repeat('가', 20001))$$, pg_temp.id('c3')), '막힘: 자료는 20000자 이하여야 함', 'S-X11 자료 20001자');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, repeat('가', 1001), array['a','b','c','d'], 1, null, null, null, 'manual')$$, pg_temp.id('c3')), '막힘: 문항 본문은 1000자 이하여야 함', 'S-X11 본문 1001자');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, '본문', array[repeat('가', 301),'b','c','d'], 1, null, null, null, 'manual')$$, pg_temp.id('c3')), '막힘: 선택지는 300자 이하여야 함', 'S-X11 선택지 301자');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, '본문', array['a','b','c','d'], 1, repeat('가', 2001), null, null, 'manual')$$, pg_temp.id('c3')), '막힘: 판단 기준은 2000자 이하여야 함', 'S-X11 판단 기준 2001자');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, '본문', array['a','b','c','d'], 1, null, repeat('가', 2001), null, 'manual')$$, pg_temp.id('c3')), '막힘: 근거 문장은 2000자 이하여야 함', 'S-X11 근거 2001자');
select pg_temp.blocked(format($$select public.qz_save_question(%L, null, '본문', array['a','b','c','d'], 1, null, null, repeat('가', 301), 'manual')$$, pg_temp.id('c3')), '막힘: 근거의 출처는 300자 이하여야 함', 'S-X11 출처 301자');
select public.qz_save_source(pg_temp.id('c3'), repeat('가', 19900) || E'\n한라산은 남한에서 가장 높은 산이다.\n높이는 1947미터이다.');
select pg_temp.ok((select char_length(source_text) <= 20000 and char_length(source_text) > 19900 from public.qz_contest_sources where contest_id = pg_temp.id('c3')), 'S-X11 자료 20000자 이하는 저장됨');

-- S-X12: 같은 문항 ID를 대소문자만 바꿔 두 번 → 「막힘」 (진행 중 대회 c4, 응시자4)
reset role;
with t as (
  insert into public.qz_contests (setter_id, title, starts_at, ends_at)
  values (pg_temp.id('s1'), '시험 대회 C4', now() - interval '1 minute', now() + interval '30 minutes') returning id)
insert into t_ids select 'x_c4', id from t;
insert into public.qz_questions (contest_id, body, choices, correct_choice, approved, evidence, evidence_source, origin)
select pg_temp.id('x_c4'), '시험 문항 ' || n, array['가','나','다','라'], 1, true, 'e', 's', 'manual' from generate_series(1, 5) n;
select pg_temp.as_user('p4');
insert into t_ids select 'x_a', public.qz_start_attempt(pg_temp.id('x_c4'));
insert into t_ids select 'x_aq', question_id from public.qz_attempt_items where attempt_id = pg_temp.id('x_a') order by position limit 1;
select pg_temp.blocked(format($$select public.qz_submit_attempt(%L, %L::jsonb)$$, pg_temp.id('x_a'),
  jsonb_build_object(lower(pg_temp.id('x_aq')::text), 1, upper(pg_temp.id('x_aq')::text), 2)::text), '막힘: 같은 문항의 답이 두 번 있음', 'S-X12 같은 문항 ID 대소문자 두 번');
select pg_temp.ok((select submitted_at is null from public.qz_attempts where id = pg_temp.id('x_a')), 'S-X12 막힌 뒤 응시는 미제출 그대로');
select pg_temp.ok((public.qz_submit_attempt(pg_temp.id('x_a'), jsonb_build_object(upper(pg_temp.id('x_aq')::text), 1)) ->> 'status') = 'submitted', '대문자 문항 ID 한 번은 정상 제출');

-- S-X10: setter_id를 읽을 수 없음, 보조 함수 qz_trim 직접 호출 불가
set local role authenticated;
select pg_temp.blocked('select setter_id from public.qz_contests', 'permission denied', 'S-X10 로그인 사용자 setter_id 읽기');
select pg_temp.blocked($$select public.qz_trim(' a ')$$, 'permission denied', 'qz_trim 직접 호출(S-W12)');
select pg_temp.ok((select count(*) >= 1 from (select id, title, starts_at, ends_at from public.qz_contests) t), '로그인 사용자는 setter_id 밖의 대회 열을 읽음');
select pg_temp.as_user('s1');
select pg_temp.ok((select count(*) = 3 from public.qz_questions where contest_id = pg_temp.id('c3') and approved), '정책 바꾼 뒤에도 출제자1은 자기 대회 문항을 읽음');
select pg_temp.as_user('s2');
select pg_temp.ok((select count(*) = 0 from public.qz_questions where contest_id = pg_temp.id('c3')), '정책 바꾼 뒤에도 출제자2는 남의 대회 문항을 못 읽음');
select pg_temp.ok((select count(*) = 0 from public.qz_contest_sources where contest_id = pg_temp.id('c3')), '정책 바꾼 뒤에도 출제자2는 남의 대회 자료를 못 읽음');
reset role;
set local role anon;
select pg_temp.as_user(null);
select pg_temp.blocked('select setter_id from public.qz_contests', 'permission denied', 'S-X10 외부인 setter_id 읽기');
select pg_temp.blocked('select * from public.qz_contests', 'permission denied', 'S-X10 외부인 select *');
select pg_temp.ok((select count(*) >= 1 from (select id, title from public.qz_contests) t), '외부인은 setter_id 밖의 대회 열을 읽음');
reset role;

select '모든 시험 통과' as result;

rollback;
