---
name: supabase-rls
description: 이 저장소에서 Supabase 테이블, RLS 정책, 권한(GRANT/REVOKE), DB 함수(qz_…)를 만들거나 고칠 때 따르는 작성 규칙과 틀. db/migrations/의 SQL을 쓰거나 Supabase MCP로 SQL을 적용하기 전에 쓴다.
---

# Supabase RLS·DB 함수 작성 규칙 (이 저장소 전용)

근거: 설계 `docs/DESIGN.md` 2장, 3.3절, 3.4절. 설계와 이 파일이 다르면 설계를 따르고, 이 파일을 고치자고 알린다.

## 0. 작업 범위

- Supabase 프로젝트는 `jvzyyjuizdtrvuqzogca`만 다룬다. 다른 프로젝트를 만들거나, 일시정지하거나, 비용이 드는 작업은 하지 않는다. [CLAUDE.md 규칙 8]
- secret 키, `service_role`은 쓰지 않는다. 앱은 publishable 키와 사용자 JWT만 쓴다. [설계 1.2]
- SQL은 먼저 `db/migrations/NNN_이름.sql`로 저장소에 쓰고, 그 파일 그대로 적용한다(대화에서만 적용한 SQL을 남기지 않는다).
- 시험 데이터에 실제 사람의 이름·학번을 쓰지 않는다. [CLAUDE.md 규칙 5]

## 1. 테이블

- 이름은 `qz_`로 시작한다.
- 만든 직후 같은 파일에서 아래 3가지를 한다.

```sql
alter table public.qz_예시 enable row level security;
revoke all on table public.qz_예시 from anon, authenticated;
-- 읽기가 필요한 역할에만(설계 3.3절 표)
grant select on table public.qz_예시 to authenticated;
```

- **쓰기 권한(INSERT·UPDATE·DELETE)과 쓰기 정책은 만들지 않는다.** 모든 쓰기는 DB 함수로 한다. [설계 2.1-2]
- 규칙으로 정할 수 있는 것은 제약(`check`, `unique`, `not null`, 외래 키)으로도 막는다. 예: 한 응시자·한 대회에 응시 1개 → `unique (contest_id, player_id)`.

## 2. RLS 정책 (SELECT만)

```sql
create policy qz_예시_select_own on public.qz_예시
  for select to authenticated
  using (player_id = (select auth.uid()));
```

- `to` 역할을 꼭 적는다(`anon`에 필요 없으면 주지 않는다).
- `auth.uid()`는 `(select auth.uid())`로 감싸 행마다 다시 부르지 않게 한다.
- 정답(`correct_choice`)처럼 **열 단위로 숨길 값**이 있는 테이블은 행 읽기를 출제자에게만 열고, 다른 사람에게는 필요한 열만 돌려주는 함수로 준다. RLS로는 열을 숨길 수 없다. [설계 2.1-5]
- 다른 테이블을 참조하는 정책(`exists (...)`)은 참조한 테이블의 RLS에 막혀 늘 거짓이 될 수 있다. 정책을 쓴 뒤 그 역할의 토큰으로 실제 읽어 본다.

## 3. DB 함수

### 3.1 틀

```sql
create or replace function public.qz_예시(p_contest_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception '막힘: 로그인이 필요함';
  end if;
  perform public.qz_require_role('setter');
  -- 규칙 검사를 모두 여기서 하고, 통과한 뒤에만 쓴다.
end;
$$;

revoke all on function public.qz_예시(uuid) from public, anon, authenticated;
grant execute on function public.qz_예시(uuid) to authenticated;
```

### 3.2 규칙

1. `security definer`와 `set search_path = ''`를 늘 함께 쓰고, 함수 안의 이름은 모두 스키마를 붙인다(`public.qz_contests`, `auth.uid()`, `pg_catalog.now()`는 그대로 써도 됨).
2. 호출자는 **`auth.uid()`로만** 안다. 사용자 번호, 역할, 점수, 시각, 지각 여부를 인자로 받지 않는다. [설계 2.1-4, PRD N-9]
3. 받은 ID가 그 대회·그 응시의 것인지 확인한다(예: 문항 ID가 `p_contest_id` 대회의 문항인지). 남의 것이면 막는다.
4. 시각 판정은 `now()`로 한다. 입력 시각 글은 `qz_parse_kst`로 읽는다. [설계 6장]
5. 거절은 `raise exception '막힘: 까닭'`. 오류 글에 SQL, 키, 다른 사용자의 데이터, 정답을 넣지 않는다. [설계 2.3]
6. 돌려주는 값에 정답·판단 기준·근거·출처·자료·이메일을 넣어도 되는지 설계 3.4.2절 표로 확인한다.
7. 실행 권한: 먼저 `public, anon, authenticated`에서 회수하고, 설계 3.4.2절 표의 역할에만 준다. 보조 함수(3.4.1절)에는 아무 역할에도 주지 않는다.
8. 인자 형이 바뀌면 `create or replace`가 새 함수를 하나 더 만든다. 옛 함수를 `drop function`으로 지우고 권한을 다시 준다.
9. 동시에 두 번 불려도 규칙이 깨지지 않게 한다(예: 응시 시작은 `unique` 제약에 기대거나 `for update`로 잠근다).

## 4. 적용한 뒤 확인 (실제로 실행한 결과만 「확인했다」고 쓴다)

Supabase MCP로 아래를 조회해 설계와 대조한다.

```sql
-- RLS 켜짐
select relname, relrowsecurity from pg_class
where relnamespace = 'public'::regnamespace and relname like 'qz\_%' and relkind = 'r';

-- 테이블 권한: anon·authenticated에 INSERT/UPDATE/DELETE가 없어야 함
select table_name, grantee, privilege_type from information_schema.role_table_grants
where table_schema = 'public' and table_name like 'qz\_%' and grantee in ('anon', 'authenticated')
order by 1, 2, 3;

-- 정책
select tablename, policyname, cmd, roles, qual from pg_policies
where schemaname = 'public' order by 1, 2;

-- 함수: security definer, search_path, 실행 권한
select p.proname, p.prosecdef, p.proconfig,
       has_function_privilege('anon', p.oid, 'execute') as anon_exec,
       has_function_privilege('authenticated', p.oid, 'execute') as auth_exec
from pg_proc p
where p.pronamespace = 'public'::regnamespace and p.proname like 'qz\_%'
order by 1;
```

- MCP 조회는 관리자 권한이므로 RLS를 거치지 않는다. **규칙이 지켜지는지는 공개 키와 사용자 토큰으로 직접 요청해 본다**(`/verify-rule <시험 항목>`, 시험 계획 1.1절).
- 적용과 조회 대화는 보고서 증거가 된다(공고 §3.3-4). 세션 이름과 시각을 적어 둔다.
