-- T4: RLS, 권한, 읽기 정책 [설계 2.1, 3.3]
-- 모든 qz_ 테이블에 RLS를 켜고 anon·authenticated의 권한을 모두 회수한 뒤 읽기(SELECT)만 준다.
-- 쓰기 권한과 쓰기 정책은 만들지 않는다. 모든 쓰기는 DB 함수(004_functions.sql)로만 한다.

alter table public.qz_profiles        enable row level security;
alter table public.qz_contests        enable row level security;
alter table public.qz_contest_sources enable row level security;
alter table public.qz_questions       enable row level security;
alter table public.qz_attempts        enable row level security;
alter table public.qz_attempt_items   enable row level security;
alter table public.qz_responses       enable row level security;

revoke all on table
  public.qz_profiles, public.qz_contests, public.qz_contest_sources, public.qz_questions,
  public.qz_attempts, public.qz_attempt_items, public.qz_responses
from anon, authenticated;

-- qz_profiles: 자기 행만 [PRD R-VIS-9]
grant select on table public.qz_profiles to authenticated;
create policy qz_profiles_select_own on public.qz_profiles
  for select to authenticated
  using (user_id = (select auth.uid()));

-- qz_contests: 누구나(외부인 포함) [공고 §2.1]
grant select on table public.qz_contests to anon, authenticated;
create policy qz_contests_select_all on public.qz_contests
  for select to anon, authenticated
  using (true);

-- qz_contest_sources: 그 대회의 출제자만 [PRD 4.3]
grant select on table public.qz_contest_sources to authenticated;
create policy qz_contest_sources_select_owner on public.qz_contest_sources
  for select to authenticated
  using (exists (
    select 1 from public.qz_contests c
    where c.id = qz_contest_sources.contest_id and c.setter_id = (select auth.uid())
  ));

-- qz_questions: 그 대회의 출제자만(정답·초안·근거) [공고 §2.3-1]
grant select on table public.qz_questions to authenticated;
create policy qz_questions_select_owner on public.qz_questions
  for select to authenticated
  using (exists (
    select 1 from public.qz_contests c
    where c.id = qz_questions.contest_id and c.setter_id = (select auth.uid())
  ));

-- qz_attempts: 자기 응시만
grant select on table public.qz_attempts to authenticated;
create policy qz_attempts_select_own on public.qz_attempts
  for select to authenticated
  using (player_id = (select auth.uid()));

-- qz_attempt_items: 자기 응시의 행만
grant select on table public.qz_attempt_items to authenticated;
create policy qz_attempt_items_select_own on public.qz_attempt_items
  for select to authenticated
  using (exists (
    select 1 from public.qz_attempts a
    where a.id = qz_attempt_items.attempt_id and a.player_id = (select auth.uid())
  ));

-- qz_responses: 자기 응시의 행만 [공고 §2.3-3]
grant select on table public.qz_responses to authenticated;
create policy qz_responses_select_own on public.qz_responses
  for select to authenticated
  using (exists (
    select 1 from public.qz_attempts a
    where a.id = qz_responses.attempt_id and a.player_id = (select auth.uid())
  ));
