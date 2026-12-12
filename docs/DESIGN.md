# 설계: 공정한 온라인 퀴즈 대회 웹 앱

## 0. 문서 정보

- 기준 문서: `docs/기말_과제_공고_261204.pdf`(이하 공고), `docs/PRD.md`(이하 PRD)
- 이 문서는 PRD의 요구사항을 어떻게 만들지 정한다. PRD와 다른 것은 정하지 않는다.
- 근거 표기: `[공고 §2.2-3]`, `[PRD R-ATT-5]`
- **【설계 결정】**: PRD가 설계로 넘긴 것(PRD 9장 Q3~Q8)이나 PRD에 없는 구현 방법을 이 문서에서 정한 것
- **【미정】**: 구현할 때 실제로 실행해 보고 정할 것

### 0.1 PRD 9장 열린 질문의 처리

| PRD 질문 | 이 문서의 결정 | 위치 |
|---|---|---|
| Q3 접근 제한 방식 | 강의 8장 방식(Supabase 로그인 + RLS). 규칙 검사와 쓰기는 DB 함수가 맡음 | 2장 |
| Q4 AI 모델, 초안 수, 응답 형식 | 오픈라우터 무료 모델, 한 번에 초안 최대 3개, JSON 응답 | 7장 |
| Q5 제출 전 고른 답의 복원 | 브라우저 `localStorage`에 둠(서버에 저장하지 않음) | 5.4 |
| Q6 출처의 숫자 자동 판정 | PRD대로 하지 않음(출처 칸이 비었는지만 검사) | 3.5 |
| Q7 화면 이탈 감지 | `visibilitychange`(탭 전환)와 `blur`(창 전환), 한 번 벗어남에 1회 | 5.5 |
| Q8 추가 데이터 위치 | 3장 표 | 3장 |

---

## 1. 구조

### 1.1 기술 구성 [공고 §2.7.1, PRD N-1]

| 부분 | 기술 | 맡는 일 |
|---|---|---|
| 웹 앱 | Next.js (App Router, TypeScript) | 화면, 로그인 흐름, AI 초안 서버 코드 |
| 배포 | Vercel | Production 배포(기본 브랜치 `main`) |
| DB | Supabase Postgres | 테이블, 제약, RLS, **규칙 검사와 모든 쓰기(DB 함수)** |
| 로그인 | Supabase Auth | 깃허브 로그인, 채점용 이메일·비밀번호 로그인 |
| AI | 오픈라우터 무료 모델 | 문항 초안 (서버 코드에서만 호출) |

### 1.2 전체 흐름

```mermaid
flowchart LR
  B[브라우저] -- "publishable 키 + 사용자 JWT<br/>읽기(RLS) / RPC(DB 함수)" --> S[(Supabase<br/>Postgres + Auth)]
  B -- "화면 요청" --> N[Next.js 서버<br/>Vercel]
  N -- "publishable 키 + 사용자 JWT(쿠키)<br/>읽기 / RPC" --> S
  B -- "POST /api/ai-draft" --> N
  N -- "OPENROUTER_API_KEY" --> O[오픈라우터]
```

- 브라우저와 Next.js 서버는 **같은 권한**(publishable 키 + 로그인한 사용자의 JWT)으로 Supabase에 요청한다. 서버만 가진 특별 권한은 없다.
- **【설계 결정】 Supabase secret 키는 쓰지 않는다.** 앱 코드, Vercel 환경 변수 어디에도 두지 않는다. 까닭: 쓰지 않으면 새어 나갈 일도 없고, 모든 요청이 RLS와 DB 함수를 거친다.
- 오픈라우터 키만 Next.js 서버 쪽 환경 변수에 둔다(`NEXT_PUBLIC_` 접두어 없음). [공고 §2.7.1, PRD N-3]

### 1.3 환경 변수 (이름만)

| 이름 | 위치 | 브라우저 노출 | 용도 |
|---|---|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | Vercel, `.env.local` | 됨(공개 값) | Supabase 프로젝트 주소 |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Vercel, `.env.local` | 됨(공개 값) | publishable 키(옛 이름 anon 키) [공고 §4.1-3] |
| `OPENROUTER_API_KEY` | Vercel, `.env.local` | **안 됨** | 오픈라우터 호출 |
| `OPENROUTER_MODEL` | Vercel, `.env.local` | 안 됨 | (선택) 쓸 무료 모델 ID를 쉼표로. 비우면 7.2의 기본 순서 |
| `NEXT_PUBLIC_VERCEL_GIT_COMMIT_SHA` | Vercel이 자동으로 넣음 | 됨 | `build-sha` 표시 [공고 §2.6.9] |

- `.env.local`은 `.gitignore`에 넣고 커밋하지 않는다. [공고 §3.2-3, CLAUDE.md 규칙 3·4]
- `submitter` 값은 비밀이 아니므로 화면 아래 공통 요소의 상수로 코드에 넣는다. 값은 화면을 만들 때 넣는다. [PRD F-FOOT-2]

### 1.4 폴더 구성 【설계 결정】

```
app/
  layout.tsx                 공통 머리(로그인 상태, logout) + 공통 아래(build-sha, submitter)
  page.tsx                   /            첫 화면: 대회 목록
  login/page.tsx             /login       로그인
  auth/callback/route.ts     /auth/callback  깃허브 인증 복귀
  onboarding/page.tsx        /onboarding  역할 선택(역할 없는 사용자만)
  contests/new/page.tsx      /contests/new 대회 개최
  contests/[id]/page.tsx     /contests/[id] 대회 화면
  contests/[id]/attempt/page.tsx      응시 화면
  contests/[id]/my/page.tsx           내 답안
  contests/[id]/leaderboard/page.tsx  순위표
  contests/[id]/attempts/page.tsx     응시 목록(출제자)
  api/ai-draft/route.ts      AI 초안(서버 코드)
lib/
  supabase/server.ts         서버용 클라이언트(@supabase/ssr, 쿠키)
  supabase/browser.ts        브라우저용 클라이언트
  rpc.ts                     DB 함수 호출과 오류→result 글 변환
  time.ts                    한국 시각 표시
middleware.ts                로그인 세션 갱신
db/
  schema.sql                 마감 판의 DB 정의(공고 §2.7.2)
  migrations/                개발 중 SQL
```

---

## 2. 접근 제한 [공고 §2.4, §2.7.1, PRD N-2, R-BLK-2]

### 2.1 원칙

1. **강의 8장 방식**: Supabase 로그인과 RLS를 쓴다. [공고 §2.7.1]
2. **모든 쓰기는 DB 함수로만 한다.** `qz_` 테이블에는 `anon`, `authenticated` 역할의 INSERT·UPDATE·DELETE 권한을 주지 않고, 쓰기 RLS 정책도 만들지 않는다.
3. 규칙 검사(역할, 소유자, 시각, 개수, 승인 조건, 한 번만 응시, 제한 시간)는 **DB 함수 안에서** 한다. 브라우저에서 publishable 키로 테이블이나 함수를 직접 불러도 공고 2장의 규칙이 깨지지 않는다.
4. DB 함수는 `SECURITY DEFINER`, `SET search_path = ''`로 만들고, 함수 안에서 `auth.uid()`로 호출한 사람을 확인한다. 브라우저가 보낸 사용자 번호, 점수, 시각, 역할은 받지 않는다. [PRD N-9]
5. 읽기도 필요한 것만 연다. 정답(`correct_choice`)처럼 **열 단위로 숨겨야 하는 값**이 있는 테이블은 행 읽기를 출제자에게만 열고, 다른 사람에게는 필요한 열만 돌려주는 DB 함수로 준다.
6. 시각 판정은 DB의 `now()`(서버 시각)로 한다. [공고 §2.2-5]
7. **화면은 보조이다.** 화면에서 버튼을 숨기거나 「막힘」을 보이는 것은 사용 편의를 위한 것이고, 막는 일은 DB가 한다.

### 2.2 화면의 금지 동작 표시 방식 【설계 결정】 [공고 §2.4]

| 경우 | 화면 처리 | 까닭 |
|---|---|---|
| 역할 때문에 할 수 없는 동작 (예: 응시자에게 대회 개최, 외부인에게 응시) | 단추를 **숨김** | 역할은 바뀌지 않으므로 보일 까닭이 없다 |
| 시각·상태 때문에 막히는 동작 (예: 시작 전 응시, 시작 뒤 문항 수정, 두 번째 응시, 조건이 안 맞는 승인) | 단추를 보이고, 누르면 DB 함수의 거절을 받아 `result`에 「막힘: 까닭」 | 서버 판정을 그대로 보여 주므로 화면과 서버의 판정이 어긋나지 않는다 |

- 예외: `question-approve`는 승인한 문항에는 두지 않는다. [공고 §2.6.5]
- 예외: `start-attempt`는 이미 시작한 응시가 있으면 두지 않고 「이어 풀기」 링크(표지 없음)를 둔다. [공고 §2.6.6]

### 2.3 DB 함수의 오류 형식

- 규칙에 어긋나면 함수는 `RAISE EXCEPTION '막힘: 까닭'`으로 거절한다(예: `막힘: 대회가 이미 시작됨`).
- `lib/rpc.ts`는 오류 글이 「막힘」으로 시작하면 그대로 `result`에 보이고, 그 밖의 오류는 「막힘: 요청을 처리하지 못했습니다」로 바꿔 보인다. 오류 글에 SQL, 키, 다른 사용자의 데이터를 담지 않는다. [PRD N-9]

---

## 3. DB 설계 [공고 §2.7.2, §2.7.3, PRD 6장]

### 3.1 테이블과 열

공고 §2.7.3의 테이블과 열 이름은 **그대로** 둔다. 아래 표에서 **굵은 글씨**가 공고의 열이고, 나머지는 더한 열이다.

#### `qz_profiles`

| 열 | 타입 | 제약 | 비고 |
|---|---|---|---|
| **`user_id`** | `uuid` | PK, FK → `auth.users(id)` ON DELETE CASCADE | 로그인한 사용자의 고유 번호 |
| **`display_name`** | `text` | NOT NULL, 길이 1~40 | 이메일을 넣지 않음 [PRD R-ROLE-7] |
| **`role`** | `text` | NOT NULL, CHECK `role IN ('setter','player')` | 바뀌지 않음 [PRD R-ROLE-1] |
| `created_at` | `timestamptz` | NOT NULL DEFAULT `now()` | |

#### `qz_contests`

| 열 | 타입 | 제약 | 비고 |
|---|---|---|---|
| **`id`** | `uuid` | PK DEFAULT `gen_random_uuid()` | |
| **`setter_id`** | `uuid` | NOT NULL, FK → `qz_profiles(user_id)` | |
| **`title`** | `text` | NOT NULL, 길이 1~100 | |
| **`starts_at`** | `timestamptz` | NOT NULL | |
| **`ends_at`** | `timestamptz` | NOT NULL | |
| `created_at` | `timestamptz` | NOT NULL DEFAULT `now()` | |
| (표 제약) | | CHECK `ends_at - starts_at BETWEEN interval '6 minutes' AND interval '24 hours'` | [공고 §2.2-3] |

- 「시작 시각은 지금 이후」는 `now()`를 쓰므로 CHECK 제약이 아니라 DB 함수에서 검사한다.

#### `qz_contest_sources` (더한 테이블)

| 열 | 타입 | 제약 | 비고 |
|---|---|---|---|
| `contest_id` | `uuid` | PK, FK → `qz_contests(id)` ON DELETE CASCADE | |
| `source_text` | `text` | NOT NULL | 대회의 자료 [공고 §2.5-4] |
| `updated_at` | `timestamptz` | NOT NULL DEFAULT `now()` | |

- 【설계 결정】 자료를 `qz_contests`의 열로 두지 않고 따로 둔다. 까닭: `qz_contests`는 외부인도 읽어야 하지만, 자료는 출제자만 봐야 한다(PRD 4.3 【결정】). RLS는 행 단위이므로 테이블을 나눠 막는다.

#### `qz_questions`

| 열 | 타입 | 제약 | 비고 |
|---|---|---|---|
| **`id`** | `uuid` | PK DEFAULT `gen_random_uuid()` | |
| **`contest_id`** | `uuid` | NOT NULL, FK → `qz_contests(id)` ON DELETE CASCADE | |
| **`body`** | `text` | NOT NULL, 길이 1 이상 | |
| **`choices`** | `text[]` | NOT NULL, CHECK `array_length(choices, 1) = 4` | 선택지 4개 [공고 §2.7.3] |
| **`correct_choice`** | `smallint` | NOT NULL, CHECK `correct_choice BETWEEN 1 AND 4` | 섞기 전 번호 |
| **`approved`** | `boolean` | NOT NULL DEFAULT `false` | 초안이면 `false` |
| `criterion` | `text` | NULL 가능 | 판단 기준 [공고 §2.5-3] |
| `evidence` | `text` | NULL 가능 | 근거 문장 |
| `evidence_source` | `text` | NULL 가능 | 근거의 출처 |
| `origin` | `text` | NOT NULL, CHECK `origin IN ('manual','ai')` | 손으로 넣음 / AI 초안 |
| `created_at` | `timestamptz` | NOT NULL DEFAULT `now()` | |
| `updated_at` | `timestamptz` | NOT NULL DEFAULT `now()` | |

- 판단 기준·근거·출처는 **초안**일 때는 비어 있을 수 있다(저장은 되고, 승인에서 막힘). 승인 조건은 `qz_approve_question` 함수가 검사한다.

#### `qz_attempts`

| 열 | 타입 | 제약 | 비고 |
|---|---|---|---|
| **`id`** | `uuid` | PK DEFAULT `gen_random_uuid()` | |
| **`contest_id`** | `uuid` | NOT NULL, FK → `qz_contests(id)` ON DELETE CASCADE | |
| **`player_id`** | `uuid` | NOT NULL, FK → `qz_profiles(user_id)` | |
| **`started_at`** | `timestamptz` | NOT NULL DEFAULT `now()` | DB 시각 |
| **`submitted_at`** | `timestamptz` | NULL 가능 | NULL이면 미제출 |
| **`score`** | `integer` | NULL 가능, CHECK `score >= 0` | 제출 때 DB가 계산, 지각이면 0 |
| `is_late` | `boolean` | NULL 가능 | 제출 때 정함. NULL이면 미제출 |
| `leave_count` | `integer` | NOT NULL DEFAULT 0, CHECK `leave_count >= 0` | 화면 이탈 횟수 [공고 §2.2-8] |
| (표 제약) | | UNIQUE (`contest_id`, `player_id`) | 한 대회에 한 번 [공고 §2.2-4] |
| (표 제약) | | CHECK `(submitted_at IS NULL) = (score IS NULL) AND (submitted_at IS NULL) = (is_late IS NULL)` | 제출 상태 일관성 |

- 【설계 결정】 지각 여부를 `is_late`로 저장한다(PRD 6.2). 까닭: 순위표·응시 목록에서 쓰기 쉽고, 판정 시점의 결과가 남는다.
- 지각 판정: `submitted_at - started_at > interval '300 seconds'`이면 지각. 300초 정각은 제한 시간 안. [PRD R-ATT-5 【결정】]
- 걸린 시간(초): `floor(extract(epoch from submitted_at - started_at))::int`. 저장하지 않고 읽을 때 계산한다. [공고 §2.2-6]

#### `qz_attempt_items` (더한 테이블)

| 열 | 타입 | 제약 | 비고 |
|---|---|---|---|
| `attempt_id` | `uuid` | FK → `qz_attempts(id)` ON DELETE CASCADE | |
| `question_id` | `uuid` | FK → `qz_questions(id)` ON DELETE CASCADE | |
| `position` | `smallint` | NOT NULL, CHECK `position >= 1` | 응시 화면에 보이는 순서 |
| `choice_order` | `smallint[]` | NOT NULL, CHECK `array_length(choice_order, 1) = 4` | 보이는 순서대로 섞기 전 번호. 예: `{3,1,4,2}` |
| (표 제약) | | PK (`attempt_id`, `question_id`), UNIQUE (`attempt_id`, `position`) | |

- 【설계 결정】 응시를 시작할 때 그 대회의 승인된 문항 전체를 이 표에 섞어서 넣는다. 응시 화면은 이 표대로 보인다. 까닭: 새로고침해도 같은 순서 [PRD F-ATT-4 【결정】], 응시 중에 문항이 바뀌어도 응시는 시작 때의 문항 집합으로 채점한다(시작 뒤에는 문항을 못 바꾸지만 이중 안전장치).

#### `qz_responses`

| 열 | 타입 | 제약 | 비고 |
|---|---|---|---|
| **`attempt_id`** | `uuid` | NOT NULL, FK → `qz_attempts(id)` ON DELETE CASCADE | |
| **`question_id`** | `uuid` | NOT NULL, FK → `qz_questions(id)` ON DELETE CASCADE | |
| **`choice`** | `smallint` | NOT NULL, CHECK `choice BETWEEN 1 AND 4` | 섞기 전 번호 [공고 §2.7.3] |
| (표 제약) | | PK (`attempt_id`, `question_id`) | 한 문항에 답 1개 |
| (표 제약) | | FK (`attempt_id`, `question_id`) → `qz_attempt_items` | 그 응시에 나온 문항에만 답함 |

- 답하지 않은 문항은 행이 없다(틀린 것으로 계산). [PRD F-ATT-9]

### 3.2 ER 다이어그램

```mermaid
erDiagram
  auth_users ||--o| qz_profiles : "user_id"
  qz_profiles ||--o{ qz_contests : "setter_id (setter)"
  qz_profiles ||--o{ qz_attempts : "player_id (player)"
  qz_contests ||--o| qz_contest_sources : "contest_id"
  qz_contests ||--o{ qz_questions : "contest_id"
  qz_contests ||--o{ qz_attempts : "contest_id"
  qz_attempts ||--o{ qz_attempt_items : "attempt_id"
  qz_questions ||--o{ qz_attempt_items : "question_id"
  qz_attempt_items ||--o| qz_responses : "attempt_id, question_id"

  qz_profiles {
    uuid user_id PK
    text display_name
    text role "setter | player"
    timestamptz created_at
  }
  qz_contests {
    uuid id PK
    uuid setter_id FK
    text title
    timestamptz starts_at
    timestamptz ends_at
    timestamptz created_at
  }
  qz_contest_sources {
    uuid contest_id PK
    text source_text
    timestamptz updated_at
  }
  qz_questions {
    uuid id PK
    uuid contest_id FK
    text body
    text_array choices "4개"
    smallint correct_choice "1~4"
    boolean approved
    text criterion
    text evidence
    text evidence_source
    text origin "manual | ai"
  }
  qz_attempts {
    uuid id PK
    uuid contest_id FK
    uuid player_id FK
    timestamptz started_at
    timestamptz submitted_at
    integer score
    boolean is_late
    integer leave_count
  }
  qz_attempt_items {
    uuid attempt_id PK
    uuid question_id PK
    smallint position
    smallint_array choice_order
  }
  qz_responses {
    uuid attempt_id PK
    uuid question_id PK
    smallint choice "1~4"
  }
```

### 3.3 권한(GRANT)과 RLS 정책

모든 `qz_` 테이블에 RLS를 켜고, 먼저 `anon`, `authenticated`의 모든 권한을 회수(`REVOKE ALL`)한 뒤 아래 읽기 권한만 준다. **쓰기 권한과 쓰기 정책은 없다.**

| 테이블 | GRANT | RLS 정책 (SELECT만) | 까닭 |
|---|---|---|---|
| `qz_profiles` | `authenticated`: SELECT | 자기 행만: `user_id = auth.uid()` | 다른 사람의 프로필은 순위표 함수로만 [PRD R-VIS-9] |
| `qz_contests` | `anon`, `authenticated`: SELECT(`id`, `title`, `starts_at`, `ends_at`, `created_at`만. `setter_id`는 뺌) | 모든 행 | 외부인도 대회 목록·대회 화면을 봄 [공고 §2.1]. 출제자의 사용자 번호는 내보내지 않음(migration 005) |
| `qz_contest_sources` | `authenticated`: SELECT | 그 대회의 출제자만: `qz_is_contest_owner(contest_id)` | 자료는 출제자만 [PRD 4.3] |
| `qz_questions` | `authenticated`: SELECT | 그 대회의 출제자만: `qz_is_contest_owner(contest_id)` | 정답·초안·근거는 출제자만 [공고 §2.3-1] |
| `qz_attempts` | `authenticated`: SELECT | 자기 응시만: `player_id = auth.uid()` | 출제자는 응시 목록 함수로 |
| `qz_attempt_items` | `authenticated`: SELECT | 자기 응시의 행만 | |
| `qz_responses` | `authenticated`: SELECT | 자기 응시의 행만 | 남의 답안 금지 [공고 §2.3-3] |

- `qz_is_contest_owner(contest_id)`는 `SECURITY DEFINER` 함수로, 호출자가 그 대회의 출제자인지만 돌려준다. 로그인 사용자가 `setter_id` 열을 읽을 수 없어서 정책 안의 비교를 이 함수로 한다.
- 응시자가 자기 `qz_responses`를 읽어도 정답이나 맞고 틀림은 들어 있지 않다(정답은 `qz_questions`에 있고, 응시자는 못 읽음).
- `qz_attempts.score`는 응시자 자신이 읽을 수 있다. 「제출한 뒤 자기 점수를 바로 확인」[공고 §2.3-2]에 맞는다.

### 3.4 DB 함수

모두 `SECURITY DEFINER`, `SET search_path = ''`. `PUBLIC`에서 실행 권한을 회수하고 표의 역할에만 준다. 「호출자」는 `auth.uid()`이다.

#### 3.4.1 보조 함수 (직접 호출 불가)

| 함수 | 하는 일 |
|---|---|
| `qz_parse_kst(text) → timestamptz` | 시간대가 없는 입력(`2026-12-15T09:00`)은 `Asia/Seoul`로 읽고, 시간대가 있는 입력(`2026-12-15T09:00:00+09:00`)은 그 시간대대로 읽는다. 형식이 틀리면 `막힘: 시각 형식이 틀림` [공고 §2.6.10] |
| `qz_require_role(text) → void` | 호출자의 `qz_profiles.role`이 주어진 역할이 아니면 `막힘` (프로필이 없으면 `막힘: 역할을 먼저 고르세요`) [PRD R-ROLE-6] |
| `qz_require_owner_before_start(contest_id) → qz_contests` | 호출자가 그 대회의 출제자가 아니면 `막힘`, `now() >= starts_at`이면 `막힘: 대회가 이미 시작됨` [공고 §2.2-1, §2.2-3] |
| `qz_has_superlative(text) → boolean` | 「가장」「최초」「최고」「제일」「최대」「최소」 가운데 하나가 들어 있는지 [공고 §2.5-3] |

#### 3.4.2 호출하는 함수

| 함수 | 실행 권한 | 검사하는 규칙 | 하는 일 | 근거 |
|---|---|---|---|---|
| `qz_set_role(p_role text)` | authenticated | 이미 프로필이 있으면 `막힘: 역할은 바꿀 수 없음`. `p_role`은 `setter`/`player`만 | 프로필 생성. `display_name`은 `auth.users.raw_user_meta_data`의 `full_name` → `name` → `user_name` 순으로, 모두 없으면 「사용자」. **이메일은 쓰지 않음** | 공고 §2.1, PRD R-ROLE-1~3·7 |
| `qz_create_contest(p_title text, p_starts text, p_ends text)` → `uuid` | authenticated | 출제자만. 시작 시각 > `now()`. 길이 6분~24시간 | 대회 생성. 시각은 `qz_parse_kst`로 읽음 | 공고 §2.2-1·3, §2.6.10 |
| `qz_update_contest(p_id, p_title, p_starts, p_ends)` | authenticated | 소유자·시작 전. 위와 같은 시각 검사 | 대회 수정 | PRD F-CON-7 |
| `qz_save_source(p_contest_id, p_text)` | authenticated | 소유자·시작 전 | 자료 저장(있으면 덮어씀). **승인된 문항 가운데 근거 문장이 새 자료에 없는 것은 초안으로 되돌림** | 공고 §2.5-3·4 |
| `qz_save_question(p_contest_id, p_question_id, p_body, p_choices text[], p_correct int, p_criterion, p_evidence, p_evidence_source, p_origin)` → `uuid` | authenticated | 소유자·시작 전. 선택지 4칸, 정답 1~4, 본문 비어 있지 않음. `p_question_id`가 있으면 그 문항이 이 대회의 것인지 | 새 문항은 초안으로 생성, 기존 문항은 수정하고 **`approved = false`로 되돌림** | 공고 §2.2-1·2, PRD F-Q-3·7 |
| `qz_delete_question(p_question_id)` | authenticated | 소유자·시작 전 | 문항 삭제 | PRD F-Q-8 |
| `qz_approve_question(p_question_id)` | authenticated | 소유자·시작 전. 아직 초안. 아래 승인 조건 4가지 | `approved = true` | 공고 §2.5-3, PRD R-APV |
| `qz_list_contests()` → 표 | anon, authenticated | 없음 | 모든 대회의 `id, title, starts_at, ends_at, status`(서버 시각 기준 `before`/`running`/`ended`). 개수 제한 없음 | 공고 §2.6.1, PRD F-HOME-2·3 |
| `qz_contest_view(p_contest_id)` → 행 | anon, authenticated | 없음 | 대회 정보, 서버 시각, 정답 공개 시각, 승인된 문항 수, 호출자와의 관계(`is_owner`, 내 응시 상태) | 공고 §2.1 |
| `qz_start_attempt(p_contest_id)` → `uuid` | authenticated | 응시자만. 그 대회의 출제자가 아님. `starts_at <= now() < ends_at`. 승인된 문항 5~20개. 이 대회 응시가 없음 | 응시 생성(`started_at = now()`), 승인된 문항과 선택지 순서를 섞어 `qz_attempt_items`에 넣음 | 공고 §2.1, §2.2-3·4·7 |
| `qz_get_attempt(p_contest_id)` → JSON | authenticated | 호출자의 응시만 | 응시 상태, `started_at`, 서버 시각, `leave_count`, 문항(보이는 순서)과 선택지(보이는 순서, 각 선택지의 섞기 전 번호). **정답·판단 기준·근거·출처는 담지 않음**. 제한 시간이 지나도 미제출이면 문항을 그대로 돌려줌 | 공고 §2.2-4·5·7 |
| `qz_record_leave(p_attempt_id)` → `int` | authenticated | 호출자의 응시만, 미제출일 때만 | `leave_count + 1`, 새 값을 돌려줌. 줄이는 함수는 없음 | 공고 §2.2-8, PRD F-LEAVE-7 |
| `qz_submit_attempt(p_attempt_id, p_answers jsonb)` → JSON | authenticated | 호출자의 응시만. 아직 미제출. 답은 `{question_id: 1~4}`이며 그 응시의 문항만 | `submitted_at = now()`, 지각 판정, 응답 저장(지각도 저장), 점수 계산(지각이면 0). 돌려줌: `status`(`submitted`/`late`), `score`. **문항별 정오는 돌려주지 않음** | 공고 §2.2-4·5·6, §2.3-2 |
| `qz_my_answers(p_contest_id)` → JSON | authenticated | 호출자의 응시만 | 점수, 문항별 본문과 내 선택. `now() >= ends_at + 5분`일 때만 정답 선택지를 담음 | 공고 §2.3-1·2·3 |
| `qz_leaderboard(p_contest_id)` → 표 | anon, authenticated | 없음 | `is_late = false`인 제출만. `rank`(RANK, 점수 내림차순·걸린 초 오름차순), `display_name`, `score`, `elapsed`. 이메일 없음 | 공고 §2.3-4 |
| `qz_contest_attempts(p_contest_id)` → 표 | authenticated | 그 대회의 출제자만 | 응시마다 `display_name`, 상태(미제출/제출/지각), 점수, `leave_count` | 공고 §2.2-8, PRD F-LEAVE-6 |

#### 3.4.3 승인 조건 (`qz_approve_question`) [공고 §2.5-3, PRD R-APV]

| # | 검사 | 막을 때 `result` |
|---|---|---|
| 1 | 본문 또는 선택지 4개 중 하나에 최상급 표현이 있으면, `qz_trim(criterion)`이 비어 있지 않아야 함 | `막힘: 최상급 표현에는 판단 기준이 필요함` |
| 2 | `qz_trim(evidence)`가 비어 있지 않고, 대회 자료(`qz_contest_sources.source_text`) 안에 **글자 그대로** 있어야 함 (`strpos(source_text, qz_trim(evidence)) > 0`). 앞뒤 공백 문자만 빼고, 문장 안의 공백·줄바꿈은 바꾸지 않음. 자료가 없으면 막음 | `막힘: 근거 문장이 자료에 없음` |
| 3 | `qz_trim(evidence_source)`가 비어 있지 않아야 함 | `막힘: 근거의 출처가 없음` |
| 4 | 선택지 4개를 각각 `qz_trim`한 값이 비어 있지 않고 서로 달라야 함 | `막힘: 선택지가 서로 같음` |

- `qz_trim`은 앞뒤의 공백 문자를 모두 지운다: 반각 공백, 탭·줄바꿈 등(`[[:space:]]`), NBSP(U+00A0), U+1680, U+2000~U+200B, U+2028·U+2029, U+202F, U+205F, 전각 공백(U+3000), BOM(U+FEFF). 탭이나 전각 공백만 넣어 조건을 피하지 못하게 하려는 것이다(migration 005, TEST-PLAN S-X8·S-X9).
- 글 길이 상한(migration 005, S-X11): 자료 20,000자, 문항 본문 1,000자, 선택지 300자, 판단 기준 2,000자, 근거 문장 2,000자, 근거의 출처 300자. 넘으면 `막힘: … 이하여야 함`.

### 3.5 점수와 순위 계산

- 점수: 그 응시의 `qz_responses` 가운데 `choice = qz_questions.correct_choice`인 행의 수. 지각이면 0. [공고 §2.2-5·6]
- 순위: `RANK() OVER (ORDER BY score DESC, elapsed ASC)`. 점수와 걸린 초가 모두 같으면 같은 순위이고 다음 순위는 건너뛴다(1, 1, 3). [공고 §2.3-4]

### 3.6 `db/schema.sql`

- 마감 판(태그 `final`)에서 Supabase MCP로 현재 테이블, 제약, 정책, 함수를 SQL로 내보내 `db/schema.sql`에 둔다. [공고 §2.7.2]
- 개발 중에는 `db/migrations/`의 SQL을 차례로 적용한다.

---

## 4. 로그인과 역할

### 4.1 깃허브 로그인 [공고 §2.6.2, PRD F-AUTH-1]

1. `login-github`를 누르면 `supabase.auth.signInWithOAuth({ provider: 'github', options: { redirectTo: <배포 주소>/auth/callback } })`
2. 깃허브 인증 → Supabase → `/auth/callback`에서 코드를 세션으로 바꿈
3. 프로필이 없으면 `/onboarding`, 있으면 `/`로 보냄

설정(코드 밖):
- 깃허브 OAuth App의 콜백 주소: `https://<프로젝트ID>.supabase.co/auth/v1/callback`
- Supabase Auth의 Site URL: Vercel Production 주소. Redirect URLs에 `<배포 주소>/auth/callback`과 개발용 `http://localhost:3000/auth/callback`

### 4.2 채점용 이메일 로그인 [공고 §4.2-1, PRD F-AUTH-2]

- `/login`의 `login-email`, `login-password`, `login-submit`으로 `signInWithPassword`
- 가입 화면은 두지 않는다. 【설계 결정】 까닭: 이메일 로그인은 채점용 계정만 쓴다.
- 채점용 계정 5개는 Supabase 대시보드(Authentication → Add user, 자동 확인)로 만들고, `qz_profiles` 행은 SQL로 넣는다(역할: 출제자 2개 `setter`, 응시자 3개 `player`, 표시 이름은 공고 §4.2-1의 표). 비밀번호는 쪽지로 받은 값이며 저장소에 적지 않는다.

### 4.3 역할 선택 [PRD R-ROLE-2]

- `/onboarding`: 역할이 **없는** 사용자에게만 보인다. 역할이 있으면 `/`로 보낸다(채점용 계정은 여기에 오지 않음).
- 출제자 / 응시자 단추 → `qz_set_role`. 「한 번 고르면 바꿀 수 없음」을 안내한다.
- 이미 역할이 있는 사용자가 `qz_set_role`을 직접 불러도 DB가 막는다.

### 4.4 로그아웃

- 공통 머리의 `logout` 단추 → `supabase.auth.signOut()` → `/`

---

## 5. 화면 [공고 §2.6, PRD 5장]

### 5.1 화면 목록

| 경로 | 누가 | 내용 |
|---|---|---|
| 모든 화면(공통) | 누구나 | 머리: 로그인 상태, `logout`(로그인 시). 아래: `build-sha`, `submitter` |
| `/` | 누구나 | 대회 목록(전부, 쪽 나누기 없음), `contest-new`(출제자) |
| `/login` | 비로그인 | 이메일 로그인, 깃허브 로그인 |
| `/onboarding` | 역할 없는 로그인 사용자 | 역할 선택 |
| `/contests/new` | 출제자 | 대회 개최 양식 |
| `/contests/[id]` | 누구나 (부분은 역할별) | 대회 정보와 링크, 출제자의 자료·문항·초안, 응시자의 응시 시작 |
| `/contests/[id]/attempt` | 응시한 응시자 | 응시 화면 |
| `/contests/[id]/my` | 응시한 응시자 | 내 답안과 점수 |
| `/contests/[id]/leaderboard` | 누구나 | 순위표 |
| `/contests/[id]/attempts` | 그 대회의 출제자 | 응시 목록 |

### 5.2 화면별 `data-testid` 배치 (45개)

| 경로 | 영역 | `data-testid` | 보이는 조건 |
|---|---|---|---|
| 공통 | 머리 | `logout` | 로그인했을 때 |
| 공통 | 아래 | `build-sha` (`NEXT_PUBLIC_VERCEL_GIT_COMMIT_SHA` 앞 7자리) | 항상(로그인하지 않은 첫 화면 포함) |
| 공통 | 아래, `build-sha` 옆 | `submitter` (제출자 학번 끝 4자리와 이름) | 항상 |
| `/login` | 이메일 로그인 | `login-email`, `login-password`, `login-submit` | 비로그인 |
| `/login` | 깃허브 로그인 | `login-github` | 비로그인 |
| `/` | 대회 목록 | `contest-link` (대회마다 1개, `/contests/[id]`로) | 항상 |
| `/` | 목록 위 | `contest-new` (`/contests/new`로 가는 링크) | 출제자 |
| `/contests/new` | 개최 양식 | `contest-title`, `contest-starts`, `contest-ends`, `contest-save` | 출제자 |
| `/contests/new` | 양식 아래 | `result` (「막힘: …」) | 저장이 막혔을 때 |
| `/contests/[id]` | 대회 정보 | `leaderboard-link` (`/contests/[id]/leaderboard`로) | 항상(외부인 포함) |
| `/contests/[id]` | 자료 | `source-text`, `source-save`, `ai-draft` | 그 대회의 출제자 |
| `/contests/[id]` | 문항 양식 | `question-body`, `question-choice-1`, `question-choice-2`, `question-choice-3`, `question-choice-4`, `question-correct`, `question-criterion`, `question-evidence`, `question-evidence-source`, `question-save` | 그 대회의 출제자 |
| `/contests/[id]` | 초안·문항 목록의 카드 | 본문 글자 + `question-approve` (초안 카드에만, 카드마다 1개) | 그 대회의 출제자 |
| `/contests/[id]` | 응시 목록 링크 | 글자 「응시 목록」 링크(표지 없음, `/contests/[id]/attempts`로) | 그 대회의 출제자 |
| `/contests/[id]` | 응시 | `start-attempt` | 응시자이고 이 대회 응시가 없을 때. 있으면 「이어 풀기」 링크(표지 없음) |
| `/contests/[id]` | 내 답안 | `my-answers-link` (`/contests/[id]/my`로) | 응시자이고 제출했을 때 |
| `/contests/[id]` | 결과 | `result` (「막힘」「실패」) | 동작의 결과가 있을 때 |
| `/contests/[id]/attempt` | 문항 | `attempt-question` (보이는 순서대로, 전체를 1개 화면에) | 응시 중·제한 시간 뒤 미제출 |
| `/contests/[id]/attempt` | 선택지 | `answer-choice` (각 `attempt-question` **안에** 4개) | 같음 |
| `/contests/[id]/attempt` | 제출 | `submit-answers` | 미제출 |
| `/contests/[id]/attempt` | 결과 | `result` (「제출: …」「지각: …」「막힘: …」) | 제출 뒤 |
| `/contests/[id]/my` | 내 답안 | `my-answers` > `my-score`, `my-answer-row` > `my-choice`, `correct-choice`(정답 공개 뒤에만) | 응시자 자신 |
| `/contests/[id]/leaderboard` | 순위표 | `leaderboard-row` > `rank`, `name`, `score`, `elapsed` (숫자만) | 항상(외부인 포함) |
| `/contests/[id]/attempts` | 응시 목록 | 행마다 `leave-count` | 그 대회의 출제자 |

- `contest-new`는 대회 개최 칸이 첫 화면에 없으므로 둔다. [공고 §2.6.3]
- `my-answers`, 순위표, 응시 목록을 대회 화면이 아니라 따로 둔 화면으로 정했으므로 `my-answers-link`, `leaderboard-link`, 「응시 목록」 링크를 대회 화면에 둔다. [공고 §2.6.1, §2.6.7, §2.6.8]
- 초안 카드 안에는 그 초안의 본문만 글자로 둔다(입력 칸 값이 아님). 다른 초안의 본문을 같은 카드에 두지 않는다. [공고 §2.6.10]
- `my-answer-row` 안에는 정답 공개 전에 「정답」「오답」「맞음」「틀림」, ✓ 같은 글을 두지 않는다. [공고 §2.6.7]
- 승인한 문항 카드에는 `question-approve`를 두지 않고 「승인됨」 글자만 둔다. 승인 취소 단추는 없다. [PRD F-Q-9]

### 5.3 대회 화면의 흐름

- 출제자: 자료 붙여 넣기 → `source-save` → `ai-draft` 또는 손으로 문항 입력 → `question-save`(초안) → 카드의 `question-approve`
- 응시자: `start-attempt` → `/contests/[id]/attempt`로 이동. 이미 응시가 있으면 「이어 풀기」로 같은 응시 화면
- 외부인: 대회 정보와 `leaderboard-link`만. 문항은 보이지 않음 [PRD 4.3 【결정】]

### 5.4 응시 화면

- `qz_get_attempt`의 결과대로 문항 전체를 한 화면에 보인다. [공고 §2.6.6]
- 남은 시간 표시: `300초 - (서버 시각 - started_at)`. 서버 시각과 브라우저 시각의 차이를 처음 받을 때 계산해 보정한다. 표시용이며 판정은 DB가 한다.
- 제한 시간이 지나도 문항과 선택지, `submit-answers`를 그대로 둔다(지각 제출 가능). [공고 §2.2-5]
- 【설계 결정】 제출 전에 고른 답은 `localStorage`(키: 응시 ID)에 두어 새로고침 뒤 복원한다. 서버에는 제출 때 한꺼번에 보낸다. [PRD F-ATT-10, Q5]
- 화면 이탈 안내: 「응시 화면을 N번 벗어났습니다. 이 횟수는 출제자에게 보입니다.」 [공고 §2.2-8]

### 5.5 화면 이탈 감지 [공고 §2.2-8, PRD Q7]

- 【설계 결정】 `document.visibilitychange`가 `hidden`이 될 때(다른 탭) 또는 `window.blur`가 일어날 때(다른 창) 「벗어남」으로 보고 `qz_record_leave`를 1회 부른다.
- 한 번 벗어나는 동안 두 이벤트가 함께 일어나도 1회만 센다: 벗어남을 센 뒤에는 `visible`이 되고 `focus`가 돌아올 때까지 다시 세지 않는다.
- 미제출 응시 화면에서만 센다. 제출 뒤에는 DB도 늘리지 않는다.

### 5.6 `result` 글

| 상황 | 글 |
|---|---|
| 제한 시간 안 제출 | `제출: 점수 N점` |
| 지각 제출 | `지각: 제한 시간이 지나 0점으로 처리됨` |
| 규칙에 막힘 | `막힘: <DB 함수가 준 까닭>` |
| AI 초안 실패 | `실패: AI 초안을 만들지 못했습니다. 아래 칸에 문항을 직접 입력하세요.` |

---

## 6. 시각 [공고 §2.2-5, §2.6.10, PRD N-10~12]

- **입력:** `contest-starts`, `contest-ends`는 `<input type="datetime-local">`로 둔다. 입력값 문자열(예: `2026-12-15T09:00`)을 **그대로** DB 함수로 보내고, `qz_parse_kst`가 한국 시각으로 읽는다. 시간대가 붙은 글(`…+09:00`)도 그대로 읽는다.
  - 까닭: 채점 브라우저의 시간대와 무관하게 서버(DB)가 한국 시각으로 읽게 한다.
- **판정:** 시작 시각이 지금 이후인지, 대회가 진행 중인지, 시작 뒤 변경인지, 제한 시간, 정답 공개 시각은 모두 DB의 `now()`로 판정한다. `started_at`, `submitted_at`도 DB가 `now()`로 넣는다.
- **표시:** 화면의 시각은 `Intl.DateTimeFormat('ko-KR', { timeZone: 'Asia/Seoul' })`로 한국 시각으로 보인다.
- **정답 공개 시각:** `ends_at + interval '5 minutes'` [공고 §2.3-1]

---

## 7. AI 초안 [공고 §2.5, §2.6.4, PRD 3.6]

### 7.1 흐름

1. 출제자가 `ai-draft`를 누름 → 브라우저가 `POST /api/ai-draft { contestId, sourceText }`
2. 서버 코드(`app/api/ai-draft/route.ts`)
   1. 쿠키의 세션으로 사용자를 확인. 로그인하지 않았으면 401
   2. `qz_save_source(contestId, sourceText)`를 **사용자의 권한으로** 호출 → 소유자·시작 전 검사도 여기서 됨. 막히면 그 「막힘」을 돌려줌
   3. 오픈라우터 호출(`OPENROUTER_API_KEY`, `OPENROUTER_MODEL`). 시간 제한을 둔다(값은 구현 때 정함)
   4. 응답 JSON을 검사해, 형식이 맞는 초안마다 `qz_save_question(..., p_origin => 'ai')`를 사용자의 권한으로 호출 → 모두 **초안**으로 저장
3. 하나라도 저장되면 화면에 새 초안 카드가 보인다. 승인 조건은 손으로 넣은 문항과 같다. [공고 §2.5-3]

### 7.2 모델과 프롬프트

- 【설계 결정】 오픈라우터의 **무료 모델**(모델 ID가 `:free`로 끝나는 것)을 쓴다. 모델 ID는 `OPENROUTER_MODEL` 환경 변수로 바꿀 수 있게 한다.
- 【설계 결정】 기본 순서: `nvidia/nemotron-3.5-super-vl:free` → 실패하면 `google/gemma-4-26b-a4b-it:free`. 둘 다 실패하면 7.3의 실패 처리. `OPENROUTER_MODEL`에 `:free` 모델을 쉼표로 적으면 그 순서를 쓴다(유료 모델 ID는 버림). 모델 하나의 시간 제한은 25초, API 경로의 `maxDuration`은 60초. (T10)
  - 이 두 모델이 실제로 한국어 JSON을 돌려주는지는 배포 앱에서 확인한다(개발 컨테이너에서는 openrouter.ai에 닿지 않음).
- 【설계 결정】 한 번에 초안을 **최대 3개** 요청한다. 까닭: 무료 모델의 호출 횟수 제한 안에서 한 번 누를 때 쓸 만한 수.
- 프롬프트에 요구할 것: 자료 안의 문장을 **그대로** 근거 문장으로 쓸 것, 출처, 최상급 표현을 쓰면 판단 기준, 서로 다른 선택지 4개, 정답 번호. 응답은 JSON 배열.

### 7.3 실패 처리 [공고 §2.5-2, §2.6.4, PRD F-AI-3]

아래 가운데 하나면 **실패**로 본다.
- 키가 없음, 네트워크 오류, 시간 초과, 오픈라우터가 오류 상태를 돌려줌
- 응답을 JSON으로 읽을 수 없음, 형식이 맞는 초안이 하나도 없음

실패하면 서버는 `{ ok: false }`를 돌려주고, 화면은 `result`에 「실패: AI 초안을 만들지 못했습니다. 아래 칸에 문항을 직접 입력하세요.」를 보이고 `question-body` 칸으로 초점을 옮긴다. 오류 글에 키나 오픈라우터의 원문 응답을 담지 않는다.

---

## 8. 시험과 점검 (시험 계획의 바탕)

- 상세는 `docs/TEST-PLAN.md`에서 정한다. 설계에서 정한 원칙:
  - 규칙 시험은 **화면을 거치지 않고** publishable 키와 각 계정의 세션으로 테이블·함수를 직접 불러, DB가 막는지 본다(공고 §3.1.1 허점 점검).
  - 화면 시험은 Playwright MCP로 배포 앱에서 한다(공고 §3.3-4).
  - RLS와 권한은 Supabase MCP로 확인한다(공고 §3.3-4).
  - 화면마다 공고 §2.6.11의 표지 점검 코드를 돌린다.

---

## 9. 공고·PRD와의 대응

| 공고·PRD | 설계 |
|---|---|
| 공고 §2.1, PRD 2장 역할 | 3.1 `qz_profiles`, 3.4 `qz_set_role`, 4.3 |
| 공고 §2.2-1·2 개최·등록·승인 | `qz_create_contest`, `qz_save_question`, `qz_approve_question` |
| 공고 §2.2-3 시각·길이·조건·시작 뒤 변경 금지 | `qz_contests` CHECK, `qz_require_owner_before_start`, `qz_start_attempt` |
| 공고 §2.2-4 한 번만·이어 풀기 | UNIQUE(`contest_id`,`player_id`), `qz_get_attempt` |
| 공고 §2.2-5 5분·지각·서버 시각 | `qz_submit_attempt`, `is_late`, 6장 |
| 공고 §2.2-6 점수·동점·걸린 시간 | 3.5 |
| 공고 §2.2-7 순서 섞기 | `qz_attempt_items` |
| 공고 §2.2-8 화면 이탈 | `leave_count`, `qz_record_leave`, 5.5 |
| 공고 §2.3 정답 공개·보는 범위 | 3.3 RLS, `qz_my_answers`, `qz_leaderboard`, `qz_contest_attempts` |
| 공고 §2.4 금지 동작 표시 | 2.2, 2.3, 5.6 |
| 공고 §2.5 AI 초안·승인 조건 | 3.4.3, 7장 |
| 공고 §2.6 `data-testid` | 5.2 |
| 공고 §2.7.1 배포·접근 제한·키 | 1장, 2장 |
| 공고 §2.7.2~2.7.3 DB | 3장 |
