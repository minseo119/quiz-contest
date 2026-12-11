-- T4·T5 적용 뒤 조회 [PLAN T4·T5 확인 방법, 공고 §2.7.3, §3.3-4]
-- Supabase MCP의 execute_sql로 실행한다. 읽기만 한다.

-- 1. 테이블 목록과 RLS 켜짐
select c.relname as table_name, c.relrowsecurity as rls_enabled
from pg_class c
where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and c.relname like 'qz\_%'
order by 1;

-- 2. anon·authenticated의 테이블 권한(SELECT만 있어야 함)
select table_name, grantee, string_agg(privilege_type, ', ' order by privilege_type) as privileges
from information_schema.role_table_grants
where table_schema = 'public' and table_name like 'qz\_%' and grantee in ('anon', 'authenticated')
group by 1, 2
order by 1, 2;

-- 3. 공고 §2.7.3의 테이블과 열이 그대로 있는지
with required(table_name, column_name) as (values
  ('qz_profiles', 'user_id'), ('qz_profiles', 'display_name'), ('qz_profiles', 'role'),
  ('qz_contests', 'id'), ('qz_contests', 'setter_id'), ('qz_contests', 'title'),
  ('qz_contests', 'starts_at'), ('qz_contests', 'ends_at'),
  ('qz_questions', 'id'), ('qz_questions', 'contest_id'), ('qz_questions', 'body'),
  ('qz_questions', 'choices'), ('qz_questions', 'correct_choice'), ('qz_questions', 'approved'),
  ('qz_attempts', 'id'), ('qz_attempts', 'contest_id'), ('qz_attempts', 'player_id'),
  ('qz_attempts', 'started_at'), ('qz_attempts', 'submitted_at'), ('qz_attempts', 'score'),
  ('qz_responses', 'attempt_id'), ('qz_responses', 'question_id'), ('qz_responses', 'choice'))
select r.table_name, r.column_name, c.data_type, c.udt_name,
       case when c.column_name is null then '없음' else '있음' end as found
from required r
left join information_schema.columns c
  on c.table_schema = 'public' and c.table_name = r.table_name and c.column_name = r.column_name
order by r.table_name, r.column_name;

-- 4. 정책
select tablename, policyname, cmd, roles
from pg_policies where schemaname = 'public' and tablename like 'qz\_%'
order by 1, 2;

-- 5. 함수: security definer, search_path, 실행 권한
select p.proname, p.prosecdef as security_definer, p.proconfig as config,
       has_function_privilege('anon', p.oid, 'execute') as anon_exec,
       has_function_privilege('authenticated', p.oid, 'execute') as auth_exec
from pg_proc p
where p.pronamespace = 'public'::regnamespace and p.proname like 'qz\_%'
order by 1;
