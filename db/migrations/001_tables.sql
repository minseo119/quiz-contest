-- T4: 테이블과 제약 [설계 3.1, 공고 §2.7.3]
-- 공고 §2.7.3의 테이블·열 이름은 그대로 두고, 필요한 열과 테이블(qz_contest_sources, qz_attempt_items)을 더했다.

-- 사용자 프로필(역할) [공고 §2.1]
create table public.qz_profiles (
  user_id      uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  role         text not null check (role in ('setter', 'player')),
  created_at   timestamptz not null default now()
);

-- 대회 [공고 §2.2-3]
create table public.qz_contests (
  id         uuid primary key default gen_random_uuid(),
  setter_id  uuid not null references public.qz_profiles (user_id),
  title      text not null check (char_length(title) between 1 and 100),
  starts_at  timestamptz not null,
  ends_at    timestamptz not null,
  created_at timestamptz not null default now(),
  constraint qz_contests_length_check
    check (ends_at - starts_at between interval '6 minutes' and interval '24 hours')
);

-- 대회의 자료(출제자만 읽음) [공고 §2.5-4, 설계 3.1 【설계 결정】]
create table public.qz_contest_sources (
  contest_id  uuid primary key references public.qz_contests (id) on delete cascade,
  source_text text not null,
  updated_at  timestamptz not null default now()
);

-- 문항(초안과 승인된 문항) [공고 §2.2-1·2, §2.5-3]
create table public.qz_questions (
  id              uuid primary key default gen_random_uuid(),
  contest_id      uuid not null references public.qz_contests (id) on delete cascade,
  body            text not null check (char_length(body) >= 1),
  choices         text[] not null
                    check (array_ndims(choices) = 1 and array_lower(choices, 1) = 1
                           and array_length(choices, 1) = 4),
  correct_choice  smallint not null check (correct_choice between 1 and 4),
  approved        boolean not null default false,
  criterion       text,
  evidence        text,
  evidence_source text,
  origin          text not null check (origin in ('manual', 'ai')),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create index qz_questions_contest_id_idx on public.qz_questions (contest_id);

-- 응시 [공고 §2.2-4·5·6·8]
create table public.qz_attempts (
  id           uuid primary key default gen_random_uuid(),
  contest_id   uuid not null references public.qz_contests (id) on delete cascade,
  player_id    uuid not null references public.qz_profiles (user_id),
  started_at   timestamptz not null default now(),
  submitted_at timestamptz,
  score        integer check (score >= 0),
  is_late      boolean,
  leave_count  integer not null default 0 check (leave_count >= 0),
  constraint qz_attempts_contest_player_key unique (contest_id, player_id),
  constraint qz_attempts_submit_state_check
    check ((submitted_at is null) = (score is null) and (submitted_at is null) = (is_late is null))
);

create index qz_attempts_player_id_idx on public.qz_attempts (player_id);

-- 응시마다 섞은 문항 순서와 선택지 순서 [공고 §2.2-7, 설계 3.1 【설계 결정】]
create table public.qz_attempt_items (
  attempt_id   uuid not null references public.qz_attempts (id) on delete cascade,
  question_id  uuid not null references public.qz_questions (id) on delete cascade,
  position     smallint not null check (position >= 1),
  choice_order smallint[] not null
                 check (array_ndims(choice_order) = 1 and array_length(choice_order, 1) = 4),
  primary key (attempt_id, question_id),
  constraint qz_attempt_items_position_key unique (attempt_id, position)
);

create index qz_attempt_items_question_id_idx on public.qz_attempt_items (question_id);

-- 응답(제출한 답) [공고 §2.7.3]
create table public.qz_responses (
  attempt_id  uuid not null references public.qz_attempts (id) on delete cascade,
  question_id uuid not null references public.qz_questions (id) on delete cascade,
  choice      smallint not null check (choice between 1 and 4),
  primary key (attempt_id, question_id),
  -- 그 응시에 나온 문항에만 답할 수 있다
  constraint qz_responses_item_fkey foreign key (attempt_id, question_id)
    references public.qz_attempt_items (attempt_id, question_id) on delete cascade
);

create index qz_responses_question_id_idx on public.qz_responses (question_id);
