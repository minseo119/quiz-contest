# 공정한 온라인 퀴즈 대회 웹 앱

기말 과제 「공정한 온라인 퀴즈 대회 웹 앱」의 저장소입니다. (공고 `docs/기말_과제_공고_261204.pdf`)

## 앱 주소

https://quiz-contest-beta.vercel.app

## 쓰는 법

**출제자**
1. 깃허브 로그인 또는 이메일 로그인을 한 뒤, 처음 한 번 역할을 「출제자」로 고릅니다. 역할은 한 번 고르면 바꿀 수 없습니다.
2. 첫 화면에서 「대회 개최」를 누르고 이름과 시작·종료 시각(한국 시각, 6분 이상 24시간 이하)을 넣어 저장합니다.
3. 대회 화면에서 시작 전에 자료를 저장하고, 문항을 손으로 넣거나 「AI로 초안 만들기」로 초안을 만든 뒤 「승인」합니다. 승인된 문항이 5~20개여야 응시할 수 있고, 「응시 목록」에서 응시자의 점수와 화면 이탈 횟수를 봅니다.

**응시자**
1. 로그인한 뒤 처음 한 번 역할을 「응시자」로 고릅니다.
2. 진행 중인 대회의 화면에서 「응시 시작」을 누르고, 5분 안에 문항마다 선택지를 골라 「답안 제출」을 누르면 점수가 바로 나옵니다. 한 대회에 한 번만 응시할 수 있습니다.
3. 「내 답안 보기」에서 내 답과 점수를 보고, 정답은 대회가 끝나고 5분 뒤부터 보입니다. 「순위표」에서 순위를 봅니다.

**외부인(로그인하지 않음)**
- 첫 화면의 대회 목록, 대회 화면, 순위표를 볼 수 있습니다. 응시나 출제는 할 수 없습니다.

## 선택한 접근 제한 방식

**강의 8장 방식(Supabase 로그인과 RLS)**을 씁니다. 모든 `qz_` 테이블에 RLS를 켜고, 쓰기는 `SECURITY DEFINER` DB 함수로만 합니다. 역할, 소유자, 시각, 승인 조건, 한 번만 응시, 제한 시간 같은 규칙도 그 함수 안에서 `auth.uid()`로 검사합니다.

고른 까닭: 규칙 검사를 DB 안에 두었기 때문에, 브라우저에서 publishable 키로 테이블이나 함수를 직접 불러도 공고 2장의 규칙이 깨지지 않습니다. 화면은 단추를 숨기거나 「막힘」을 보이는 보조 역할만 합니다. 정답처럼 열 단위로 숨겨야 하는 값은 행 읽기를 출제자에게만 열고, 다른 사람에게는 필요한 열만 돌려주는 함수로 줍니다. (`docs/DESIGN.md` 2장)

## 공고 2.7.3항 목록에서 바꾼 DB 구조

목록의 테이블과 열은 이름을 바꾸거나 옮기지 않고 모두 그대로 있습니다. 아래 테이블과 열을 **더했습니다**. 전체 정의는 `db/schema.sql`에 있습니다.

### 더한 테이블

| 테이블 | 열 | 쓰임 |
|---|---|---|
| `qz_contest_sources` | `contest_id`(PK, `qz_contests.id` 참조), `source_text`, `updated_at` | 대회의 자료(대회마다 1행). 출제자만 읽음 |
| `qz_attempt_items` | `attempt_id`, `question_id`(둘이 PK), `position`, `choice_order` | 응시마다 문항을 보이는 순서(`position`)와 선택지를 섞은 순서(`choice_order`, 섞기 전 번호 4개의 배열) |

### 기존 테이블에 더한 열

| 테이블 | 더한 열 | 쓰임 |
|---|---|---|
| `qz_profiles` | `created_at` | 만든 시각 |
| `qz_contests` | `created_at` | 만든 시각 |
| `qz_questions` | `criterion`, `evidence`, `evidence_source` | 판단 기준, 근거 문장, 근거의 출처(공고 2.5절) |
| `qz_questions` | `origin` | `manual`(손으로 넣음) 또는 `ai`(AI 초안) |
| `qz_questions` | `created_at`, `updated_at` | 만든 시각, 고친 시각 |
| `qz_attempts` | `is_late` | 지각 여부(제출할 때 정함, 미제출이면 NULL) |
| `qz_attempts` | `leave_count` | 화면을 벗어난 횟수 |

`qz_responses`는 목록의 열(`attempt_id`, `question_id`, `choice`)만 있습니다. 목록 밖 테이블 `qz_attempt_items`를 참조하는 외래 키는 더했습니다.

### 권한에서 달라진 점

- `qz_contests.setter_id` 열은 그대로 있습니다. 다만 외부인과 로그인 사용자는 이 열을 직접 읽을 수 없고, 나머지 열(`id`, `title`, `starts_at`, `ends_at`, `created_at`)만 읽을 수 있습니다. (`db/migrations/005_hardening.sql`)

## 문서 경로

단계별 문서는 공고 3.3절 2번의 기본 경로에 있습니다.

| 문서 | 경로 |
|---|---|
| PRD | `docs/PRD.md` |
| 설계 | `docs/DESIGN.md` |
| 구현 계획 | `docs/PLAN.md` |
| 시험 계획 | `docs/TEST-PLAN.md` |
| 커스텀 명령어 | `.claude/commands/`, `.claude/skills/` |
| 서브에이전트 | `.claude/agents/` |
| DB 정의 | `db/schema.sql` (변경 기록은 `db/migrations/`) |
