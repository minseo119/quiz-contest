-- T5: 보조 함수 [설계 3.4.1]
-- 다른 DB 함수 안에서만 쓴다. anon·authenticated에는 실행 권한을 주지 않는다(직접 호출 불가, 시험 S-W12).

-- 시각 글을 한국 시각으로 읽는다 [공고 §2.6.10, 설계 6장]
--   시간대가 없는 글(2026-12-15T09:00)은 Asia/Seoul로, 시간대가 있는 글(…+09:00, …Z)은 그 시간대대로 읽는다.
create or replace function public.qz_parse_kst(p_text text)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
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
$$;

-- 호출자의 역할을 확인한다 [PRD R-ROLE-6]
create or replace function public.qz_require_role(p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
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
$$;

-- 호출자가 그 대회의 출제자이고 대회가 아직 시작하지 않았는지 확인하고, 대회 행을 잠가 돌려준다
-- [공고 §2.2-1, §2.2-3]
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
  if now() >= v_contest.starts_at then
    raise exception '막힘: 대회가 이미 시작됨';
  end if;
  return v_contest;
end;
$$;

-- 최상급 표현이 들어 있는지 [공고 §2.5-3]
create or replace function public.qz_has_superlative(p_text text)
returns boolean
language sql
immutable
security definer
set search_path = ''
as $$
  select coalesce(p_text, '') ~ '(가장|최초|최고|제일|최대|최소)';
$$;

revoke all on function public.qz_parse_kst(text) from public, anon, authenticated;
revoke all on function public.qz_require_role(text) from public, anon, authenticated;
revoke all on function public.qz_require_owner_before_start(uuid) from public, anon, authenticated;
revoke all on function public.qz_has_superlative(text) from public, anon, authenticated;
