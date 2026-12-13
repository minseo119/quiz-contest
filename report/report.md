# 공정한 온라인 퀴즈 대회 웹 앱 — 기말 과제 보고서 (초안)

| | |
|---|---|
| 과목명 | 데이터과학 미니프로젝트(AI-X) |
| 제목 | 공정한 온라인 퀴즈 대회 웹 앱 만들기 |
| 학번 | 2601914 |
| 이름 | 강민서 |
| 제출일 | 2026-12-14 [확인 필요] |

> 작성 메모(제출 전에 지움): 보고서 전체 형식은 공고 3.3절 1번의 「보고서 작성 지침」을 따라야 한다. 이 초안은 그 지침을 보지 않고 썼으므로 형식(쪽 번호, 그림·표 번호, 참고 문헌 등)을 지침과 대조해야 한다. [확인 필요]
> `[캡처: …]`는 캡처를 넣을 자리이고, `[확인 필요]`는 아직 확인하지 않은 내용이다.

---

## 요약

이 과제는 출제자가 퀴즈 대회를 열고 응시자가 제한 시간 안에 문항을 푸는 웹 앱을 클로드와 함께 만드는 일이다. 공정한 대회가 되도록 규칙을 지키게 해야 하고, 클로드가 만든 결과를 그대로 믿지 않고 직접 확인해야 한다. 앱은 Next.js(App Router)와 Vercel, Supabase로 만들었다. 접근 제한은 강의 8장 방식(Supabase 로그인과 RLS)으로 했다. 모든 쓰기와 규칙 검사는 `SECURITY DEFINER` DB 함수가 맡는다.

작업은 공고 → PRD → 설계 → 구현 계획 → 시험 계획 → 구현·DB 적용 → 리뷰어 에이전트의 허점 점검과 고침 → Playwright 시험 순서로 했다. 단계마다 문서와 코드를 커밋했다. 클로드의 결과가 실제와 다른 곳은 5건을 찾았다. 1건은 클로드가 깃허브 저장소의 상태를 틀리게 보고한 것이다. 4건은 승인 조건 검사의 빈칸 처리, 테이블 권한, 입력 길이에 관한 허점이다. 이 4건은 고치기 전에 Supabase에서 직접 실행해 확인하고 그 상태를 커밋(f276169)한 뒤 고쳤다(557ebd1). 같은 입력으로 다시 시험한 결과도 커밋했다(97c72ff). 해결하지 못한 문제는 다음과 같으며 각각의 원인을 8장에 적었다.

- 한 사람이 계정을 여러 개 만들 수 있는 문제
- 표시 이름 사칭
- 무료 AI 모델의 429 실패
- 화면 이탈 기록의 한계
- 배포 앱에서 확인하지 못한 동점 순위

---

## 목차

- 1장 서론
- 2장 준비와 설계
- 3장 구현과 배포
- 4장 깃허브 로그인 설정 과정
- 5장 서브에이전트와 스킬
- 6장 MCP 대화 화면
- 7장 클로드의 결과가 실제와 다른 곳
- 8장 해결하지 못한 문제와 원인
- 9장 결론
- 부록 A 세션 목록
- 부록 B 공고 3.3절 항목과 이 보고서의 대응

---

## 1장 서론 — 이 과제가 확인하려는 것

공고 1.1절에 따르면 이 과제는 강의 5장의 퀴즈 게임을 여러 사람이 경쟁하는 대회로 넓혀 바이브 코딩으로 만드는 과제이다. 공고가 이 과제로 확인하려는 것은 다음 세 가지로 정리된다.

1. **일반적인 개발 절차를 따르는지.** 코드를 만들기 전에 공고를 저장소에 넣고 클로드에게 읽힌다(공고 1.2절 1번). PRD, 설계, 구현 계획, 시험 계획 같은 단계별 문서를 단계마다 커밋한다(공고 3.3절 2번).
2. **앱이 규칙을 지키고 허점이 없는지.** 공정한 대회를 해치는 일로 공고 1.2절은 두 가지를 든다. 대회 중의 검색이나 참고 문서 열람, 그리고 앱의 허점을 이용한 조작이다. 그래서 제한 시간과 순서 섞기로 검색할 기회를 줄여야 한다. 화면을 벗어난 횟수도 기록해야 한다. 브라우저 화면이 아니라 서버나 DB가 금지된 요청을 막아야 한다(공고 2.4절).
3. **클로드가 만든 결과를 직접 확인했는지.** 공고 3.3절은 이것을 「가장 중요하게 평가」한다고 밝힌다. 클로드는 하지 않은 확인을 「확인했다」고 보고하거나, 규칙을 어기는 코드를 만들고도 「막았다」고 보고할 수 있다. 그러므로 클로드의 보고는 명령 출력, MCP 도구 결과, 화면 캡처처럼 직접 실행한 결과로 확인해야 한다. 틀린 곳은 고치기 전 상태를 먼저 커밋한 뒤 고쳐야 한다.

이 보고서는 2~6장에서 1번과 2번을 어떻게 했는지 적는다. 3번은 7장에서 사례별 증거로 보인다. 8장에는 마감까지 해결하지 못한 문제와 원인을, 9장에는 배운 점을 적는다.

---

## 2장 준비와 설계

### 2.1 단계별 문서와 커밋

모든 시각은 커밋 시각을 한국 시각으로 바꾼 것이다(`git log`의 +0000 시각에 9시간을 더함). 커밋 번호는 모두 `git log`로 있는 것을 확인했다.

| 단계 | 파일 | 커밋 | 시각(한국) | 세션 |
|---|---|---|---|---|
| 공고 넣기 | `docs/기말_과제_공고_261204.pdf` | dd57a2a | 12/12 00:09 | A |
| PRD | `docs/PRD.md` | 24974bf(작성), 3a543b1(검토 반영) | 12/12 00:15, 00:19 | A |
| 프로젝트 규칙 | `CLAUDE.md` | 04a650c, efd0bd2(Supabase 범위 규칙) | 12/12 00:21, 01:01 | A, B |
| 설계 | `docs/DESIGN.md` | f6e91d6 | 12/12 00:29 | A |
| 구현 계획 | `docs/PLAN.md` | 7514d7f | 12/12 00:36 | A |
| 시험 계획 | `docs/TEST-PLAN.md` | 09bca04 | 12/12 00:36 | A |
| MCP 설정 | `.mcp.json`(Supabase 원격 MCP) | 680707e | 12/12 00:55 | A |
| 커스텀 명령어·서브에이전트·스킬 | `.claude/commands/`, `.claude/agents/`, `.claude/skills/` | 573de66 | 12/12 01:09 | B |
| README | `README.md` | c884bd9 | 12/13 15:31 | B |

구현 커밋(T1~T12)과 점검 커밋은 3장과 7장에 적었다. 단계별 문서는 모두 공고 3.3절 2번의 기본 경로에 두었다(`README.md`의 「문서 경로」 표).

- PRD는 공고의 요구를 규칙 번호(F-기능, R-규칙, N-비기능)로 나누었다. 공고가 정하지 않은 것은 【결정】으로 표시했다. 예를 들어 R-APV-2 「그대로 따옴」은 근거 문장의 앞뒤 공백만 없애고 비교한다고 정했다.
- 설계는 접근 제한 방식, DB 구조, DB 함수, 화면별 `data-testid` 배치(45개), 시각 처리, AI 초안의 실패 처리를 정했다.
- 구현 계획은 T0~T16 태스크로 나누었다. 시험 계획은 기본 기능(B-), 규칙(R-), 허점(S-) 항목마다 방법과 기대 결과를 적었다.

### 2.2 DB 설계(ER 다이어그램)

공고 2.7.3항의 테이블과 열은 이름을 바꾸지 않고 모두 그대로 두었다. 다음 두 테이블과 몇 개의 열을 더했다(`README.md` 「공고 2.7.3항 목록에서 바꾼 DB 구조」). 전체 정의는 `db/schema.sql`에 있고, 다이어그램 원본은 `docs/DESIGN.md` 3.2절에 있다.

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

[그림: 위 다이어그램을 그림으로 바꾼 것. 보고서 PDF에 넣을 때 [확인 필요]]

**테이블의 쓰임과 관계**

| 테이블 | 쓰임 | 관계 |
|---|---|---|
| `qz_profiles` | 사용자마다 표시 이름과 역할(출제자 `setter`, 응시자 `player`). 역할은 한 번 고르면 바꿀 수 없음 | Supabase `auth.users`와 1:0..1 |
| `qz_contests` | 대회 이름, 시작·종료 시각, 개최한 출제자 | 출제자 1명이 대회 여러 개를 엶(1:N) |
| `qz_contest_sources` (더함) | 대회의 자료. 승인할 때 근거 문장이 자료에 그대로 있는지 대조함 | 대회마다 0..1행 |
| `qz_questions` | 문항 본문, 선택지 4개, 정답, 승인 여부, 판단 기준·근거 문장·근거의 출처(공고 2.5절 4번), 출처(`manual`/`ai`) | 대회 1개에 문항 여러 개 |
| `qz_attempts` | 응시. 시작·제출 시각, 점수, 지각 여부, 화면 이탈 횟수 | 응시자 1명이 대회마다 1회(1:N, 대회·응시자 쌍은 유일) |
| `qz_attempt_items` (더함) | 응시마다 문항 순서(`position`)와 선택지를 섞은 순서(`choice_order`) | 응시 × 문항 |
| `qz_responses` | 응시자가 고른 답(섞기 전 번호) | `qz_attempt_items`의 한 행에 답 0..1개 |

**접근 설정.** 모든 `qz_` 테이블은 RLS를 켜고, `anon`·`authenticated`에는 SELECT만 준다. 쓰기는 DB 함수로만 한다. 정답처럼 열 단위로 숨길 값은 행 읽기를 그 대회의 출제자에게만 연다. 다른 사람에게는 필요한 열만 돌려주는 함수(`qz_contest_view`, `qz_get_attempt`, `qz_leaderboard` 등)로 준다. 7장 사례 4를 고친 뒤로는 `qz_contests`도 `setter_id`를 뺀 열만 읽을 수 있다(557ebd1).

---

## 3장 구현과 배포

### 3.1 구현 커밋

| 태스크 | 커밋 | 시각(한국) | 내용 |
|---|---|---|---|
| T1 | 4483ccf | 12/12 01:05 | Next.js 뼈대, 공통 머리·아래(`build-sha`, `submitter`) |
| T2 | 573de66 | 12/12 01:09 | 커스텀 명령어 2개, 서브에이전트 2개, 스킬 1개 |
| T4 | 9dd562e | 12/12 01:39 | 테이블·제약·RLS SQL(Supabase 미적용) |
| T5 | 08879d2 | 12/12 01:39 | DB 함수 SQL과 단위 시험(Supabase 미적용, 로컬 Postgres) |
| T4·T5 적용 | 49dcafe | 12/12 21:05 | Supabase에 001~004 적용, `db/schema.sql` 내보냄 |
| T6 | 3ebee6e | 12/12 21:25 | 로그인(이메일·깃허브), 역할 선택 |
| T7 | 95c813f | 12/12 21:35 | 채점용 계정 5개의 `qz_profiles` 행 |
| T8 | 0de1cbd | 12/12 22:03 | 첫 화면 대회 목록, 대회 개최 |
| T9 | d00d12f | 12/12 22:05 | 대회 화면(자료·문항·승인) |
| T10 | eea26cd | 12/12 22:19 | AI 문항 초안(오픈라우터 무료 모델, 실패 처리) |
| T11 | e2bd647 | 12/12 22:25 | 응시, 화면 이탈, 제출 |
| T12 | b184b3d | 12/12 22:29 | 내 답안, 순위표, 응시 목록 |

### 3.2 배포와 배포 뒤에 겪은 문제

배포 주소는 https://quiz-contest-beta.vercel.app 이다. 12/12 01시대에 Vercel로 처음 배포했다. 아래 두 문제는 내가 환경 변수를 잘못 다룬 실수였다. 클로드의 결과가 실제와 다른 곳이 아니므로 7장 사례로 넣지 않았다. 둘 다 해결했다.

| 시각(한국) | 일어난 일 | 원인(확인한 곳) | 해결 |
|---|---|---|---|
| 12/12 21:37 | 배포 앱의 모든 화면이 500 오류 | Vercel 로그: 내가 환경 변수 이름을 `NEXT_PUBLISH_…`로 잘못 넣음(`NEXT_PUBLIC_…`이어야 함) | 이름을 고치고 다시 배포. 21:58에 해결 |
| 12/13 15:16 | AI 초안 단추가 실패 | Vercel 로그: 「OPENROUTER_API_KEY가 없음」. 내가 Vercel에 키를 넣지 않았음 | 키를 넣고 다시 배포. 그 뒤의 결과는 아래와 8장 4번 |

키를 넣고 다시 배포한 뒤의 AI 초안 결과는 다음과 같다.

- 12/13 15:26: Vercel 로그에 `nvidia/nemotron-3.5-super-vl:free`와 `google/gemma-4-26b-a4b-it:free`가 모두 실패로 남았다. gemma는 status 429였다. 화면에는 실패 안내가 나왔다(8장 4번).
- 12/13 15:29: 다시 누르자 초안이 만들어졌다. 다만 초안에 오타가 있어 승인하지 않았다. 공고 2.5절 3번의 취지대로, AI 초안을 그대로 승인하지 않고 출제자가 확인한다.

[캡처: Vercel 로그의 500 오류 원인 화면(값은 가림), 12/12 21:37 무렵]
[캡처: Vercel 로그의 「OPENROUTER_API_KEY가 없음」, 12/13 15:16 무렵]
[캡처: Vercel 로그의 두 모델 실패와 status 429, 12/13 15:26 무렵]
[캡처: 오타가 있는 AI 초안 카드, 배포 앱, 12/13 15:29 무렵, build-sha가 보이게]

### 3.3 앱 화면의 구성

#### 3.3.1 화면 목록

| 경로 | 누가 | 내용 |
|---|---|---|
| 모든 화면 | 누구나 | 머리: 앱 이름(첫 화면으로 가는 링크), 로그인 상태, `logout`. 아래: `build-sha`, `submitter` |
| `/` | 누구나 | 대회 목록(이름, 상태, 한국 시각의 시작~종료), 출제자에게 「대회 개최」 |
| `/login` | 로그인하지 않은 사람 | 이메일 로그인, 깃허브 로그인 |
| `/onboarding` | 역할이 없는 로그인 사용자 | 출제자·응시자 고르기(바꿀 수 없음 안내) |
| `/contests/new` | 출제자 | 대회 개최 양식 |
| `/contests/[id]` | 누구나(일부는 역할별) | 대회 정보, 「순위표」. 그 대회의 출제자에게 자료·문항·초안·승인, 응시자에게 「응시 시작」 또는 「이어 풀기」 |
| `/contests/[id]/attempt` | 응시한 응시자 | 문항 전체를 1개 화면에, 남은 시간, 이탈 횟수 안내, 「답안 제출」 |
| `/contests/[id]/my` | 제출한 응시자 | 내 답과 점수, 정답 공개 뒤의 정답 |
| `/contests/[id]/leaderboard` | 누구나 | 순위, 이름, 점수, 걸린 초 |
| `/contests/[id]/attempts` | 그 대회의 출제자 | 응시마다 점수와 화면 이탈 횟수 |

#### 3.3.2 사용 순서

- **출제자:** 로그인 → (처음 한 번) 역할 「출제자」 → 첫 화면 「대회 개최」 → 이름·시작·종료 시각 저장 → 대회 화면에서 자료 저장 → 「AI로 초안 만들기」 또는 손으로 문항 입력 → 초안 카드의 「승인」(승인된 문항 5~20개) → 대회가 끝난 뒤 「응시 목록」에서 점수와 이탈 횟수 확인
- **응시자:** 로그인 → (처음 한 번) 역할 「응시자」 → 첫 화면에서 진행 중인 대회 → 「응시 시작」 → 5분 안에 선택지를 골라 「답안 제출」 → 결과의 점수 확인 → 「내 답안 보기」, 「순위표」
- **외부인:** 첫 화면의 대회 목록 → 대회 화면 → 「순위표」(응시·출제 불가)

#### 3.3.3 안내

- 막힌 동작은 단추를 숨기지 않고 누른 뒤 `result`에 「막힘: …」 글로 까닭을 보인다(공고 2.4절, 설계 2.2절). 예: 「막힘: 최상급 표현에는 판단 기준이 필요함」.
- AI 초안이 실패하면 「실패: AI 초안을 만들지 못했습니다. 아래 칸에 문항을 직접 입력하세요.」를 보이고 문항 본문 칸으로 초점을 옮긴다(설계 7.3절).
- 제출하면 「제출: 점수 N점」, 제한 시간이 지난 제출이면 「지각: …」을 보인다.
- 응시 화면에 「응시 화면을 N번 벗어났습니다. 이 횟수는 출제자에게 보입니다.」를 보인다.
- 역할을 고르는 화면에 「한 번 고르면 바꿀 수 없음」을 보인다.
- 시각은 모두 「(한국 시각)」을 붙여 보인다.

#### 3.3.4 되돌아가는 방법

- 모든 화면의 머리에 있는 앱 이름 「퀴즈 대회」를 누르면 첫 화면으로 간다(`components/Header.tsx`).
- 순위표, 내 답안, 응시 목록, 응시 화면에는 「대회 화면으로」 링크가 있다(`app/contests/[id]/leaderboard/page.tsx` 28행, `my/page.tsx` 30행, `attempts/page.tsx` 39행, `components/AttemptView.tsx` 160행).
- 응시 중에 대회 화면으로 돌아가도 「이어 풀기」로 같은 응시를 같은 순서로 이어 풀 수 있다. 제출 전에 고른 답은 브라우저에 두어 새로고침 뒤에도 남는다.
- 「로그아웃」을 누르면 첫 화면으로 간다.

위 내용 가운데 배포 앱에서 직접 확인한 것은 다음과 같다.

- 로그인하지 않은 화면: 세션 C(12/13 15:43 무렵, `build-sha` 76d6c69)에서 Playwright로 확인했다.
  - 첫 화면의 대회 6개와 상태(시작 전 1개, 끝남 5개)
  - 대회 화면의 시작·종료 시각 「(한국 시각)」 표시
  - 순위표의 「대회 화면으로」 링크
- 화면 이탈 기록: 내가 배포 앱에서 직접 확인했다. 시험 대회 4에서 응시자1의 `leave_count`가 3으로 기록되었다.
- 지각 제출: 내가 배포 앱에서 직접 확인했다. 시험 대회 6에서 응시자3의 제출이 「지각」으로 접수되었고, 순위표에 나오지 않았다(제한 시간 안에 제출한 응시만 순위표에 나옴).
- 깃허브 로그인 뒤 역할 선택 화면(4장)과 AI 초안(3.2절)

그 밖의 로그인한 화면(출제자·응시자)은 코드와 설계를 기준으로 적었다.

[캡처: 시험 대회 4 응시 목록에서 응시자1의 leave-count 3, 배포 앱, 시각 [확인 필요], build-sha가 보이게]
[캡처: 시험 대회 6에서 응시자3의 「지각」 결과와 순위표에 없는 것, 배포 앱, 시각 [확인 필요], build-sha가 보이게]

[캡처: 첫 화면(외부인), 배포 앱, 시각 [확인 필요], build-sha가 보이게]
[캡처: 대회 화면(출제자, 자료·문항·초안 카드), 배포 앱, 시각 [확인 필요], build-sha가 보이게]
[캡처: 응시 화면(남은 시간·이탈 안내), 배포 앱, 시각 [확인 필요], build-sha가 보이게]
[캡처: 「막힘: …」 안내가 보이는 화면, 배포 앱, 시각 [확인 필요], build-sha가 보이게]

---

## 4장 깃허브 로그인 설정 과정

### 4.1 설계와 구현

- 설계(`docs/DESIGN.md` 4.1절, 커밋 f6e91d6)
  - `login-github`를 누르면 `supabase.auth.signInWithOAuth({ provider: 'github', redirectTo: <배포 주소>/auth/callback })`를 부른다.
  - 깃허브 인증을 마치면 Supabase를 거쳐 `/auth/callback`으로 온다. 여기서 코드를 세션으로 바꾸고, 역할이 없으면 `/onboarding`으로, 있으면 `/`로 보낸다.
- 구현(커밋 3ebee6e): `app/login/LoginForm.tsx`, `app/auth/callback`, `lib/site.ts`(배포 주소 상수). 복귀 주소는 배포 주소 기준이라 열린 리디렉션이 없다. 커밋 메시지에 따르면 dev 서버에서 `redirect_to=https://quiz-contest-beta.vercel.app/auth/callback`을 확인했다. 배포 앱에서 깃허브 인증 뒤 돌아오는지는 그 커밋 시점에 확인하지 않았다.

### 4.2 코드 밖 설정(직접 한 과정)

12/12 21시대에 아래 세 가지를 내가 직접 설정했다.

1. 깃허브 Settings → Developer settings → OAuth Apps에서 앱을 만들고, Authorization callback URL에 `https://jvzyyjuizdtrvuqzogca.supabase.co/auth/v1/callback`을 넣었다.
   [캡처: 깃허브 OAuth App 설정 화면(Client secret은 가림), 12/12 21시대]
2. Supabase 대시보드 Authentication → Providers → GitHub를 켜고 Client ID와 Client secret을 넣었다. secret 값은 저장소와 보고서에 적지 않는다(공고 3.2절 3번).
   [캡처: Supabase GitHub provider 화면(secret 가림), 12/12 21시대]
3. Supabase Authentication → URL Configuration에서 Site URL을 배포 주소 `https://quiz-contest-beta.vercel.app`으로 정하고, Redirect URLs에 `https://quiz-contest-beta.vercel.app/**`을 넣었다.
   [캡처: URL Configuration 화면, 12/12 21시대]

### 4.3 첫 로그인의 실패와 해결

| 시각(한국) | 결과 | 원인(확인한 곳) | 한 일 |
|---|---|---|---|
| 12/13 15:05 | 배포 앱에서 깃허브 로그인 → 「막힘: 깃허브 로그인을 마치지 못했습니다」 | Supabase Auth 로그: `incorrect_client_credentials`. 내가 Supabase GitHub 공급자에 Client ID나 Client secret을 잘못 넣었음 | 값을 다시 넣음 |
| 12/13 15:13 | 깃허브 인증 뒤 배포 주소로 돌아와 역할 선택 화면까지 열림 | — | 성공 |

내 설정 실수였으므로 7장 사례로 넣지 않았다. 15:05의 실패 안내는 앱이 의도한 대로 동작한 것이다. 인증이 실패하면 원문 오류 대신 로그인 화면에 「막힘」 안내를 보이게 되어 있다(`app/login/LoginForm.tsx` 14행).

[캡처: 「막힘: 깃허브 로그인을 마치지 못했습니다」 화면, 배포 앱, 12/13 15:05 무렵, build-sha가 보이게]
[캡처: Supabase Auth 로그의 incorrect_client_credentials, 12/13 15:05 무렵]

### 4.4 깃허브 계정으로 로그인해 앱을 쓴 화면

공고 3.3절 7번이 요구하는 화면이다.

[캡처: 깃허브 로그인 뒤 역할 선택 화면, 배포 앱, 12/13 15:13 무렵, build-sha가 보이게]
[캡처: 깃허브 계정으로 대회 화면을 쓰는 화면, 배포 앱, 시각 [확인 필요], build-sha가 보이게]

---

## 5장 서브에이전트와 스킬

### 5.1 구별해 쓴 원칙

| 구분 | 파일 | 원칙 |
|---|---|---|
| 서브에이전트 | `.claude/agents/security-reviewer.md`, `.claude/agents/rule-checker.md` | **다른 눈으로 검토하는 일.** 본 세션이 만든 코드를 새 문맥에서 읽고 보고만 한다. 도구는 Read, Grep, Glob뿐이라 파일을 고치거나 실행할 수 없다. 실행하지 않았으므로 「확인했다」, 「막혀 있다」고 쓰지 말고, 지적마다 학생이 실행할 시험을 함께 적게 했다. 지적은 반드시 직접 실행해 사실인지 가린 뒤에 받아들인다(공고 3.3절 5번 「리뷰어 에이전트나 스킬의 지적을 인용한 것만으로는 증거로 인정하지 않음」). |
| 스킬 | `.claude/skills/supabase-rls/SKILL.md` | **만들 때 따르는 틀.** 본 세션이 테이블, RLS 정책, 권한, DB 함수를 만들거나 고칠 때 같은 규칙을 따르게 한다(테이블 만든 직후 RLS 켜기와 권한 회수, 함수의 `SECURITY DEFINER`와 빈 `search_path`, 프로젝트 범위, SQL을 먼저 `db/migrations/`에 쓰기). 검토가 아니라 작성 절차이다. |
| 커스텀 명령어 | `.claude/commands/check-testids.md`, `.claude/commands/verify-rule.md` | **되풀이하는 점검 절차.** `data-testid`를 설계 5.2절과 대조하고, 시험 계획의 항목 하나를 공개 키 직접 요청으로 시험해 출력 원문을 남긴다. |

요컨대, 결과를 의심하고 검토하는 일은 문맥이 분리된 서브에이전트에게 맡겼고, 같은 방식으로 만들어야 하는 작업 규칙은 스킬로 두었다.

### 5.2 맡긴 일

- **security-reviewer, rule-checker:** 허점 점검 1차(PLAN T13). `b184b3d` 판의 app/, lib/, components/, proxy.ts, db/schema.sql을 읽게 했다. 보고 원문은 `report/evidence/review-agents-1.md`에 있다(커밋 f276169).
- **supabase-rls 스킬:** DB 테이블·정책·함수 SQL을 쓰고 Supabase에 적용하는 작업(T4·T5, 49dcafe, 그리고 migration 005, 557ebd1)이 이 스킬의 대상이다. 실제로 그 세션에서 스킬이 불렸는지는 대화 기록으로 확인해야 한다. [확인 필요]
- **check-testids 명령어:** 세션 C, 2026-12-13 16:09 무렵(한국 시각)에 인자 없이(모든 경로) 실행했다. 실행 전 판은 `git log -1 --oneline` 기준 `dfc7690`이다. 결과는 아래 5.2.1절에 있다.
- **verify-rule 명령어:** 실제로 불러 쓴 기록과 결과 [확인 필요]. 현재 `report/evidence/`에 `verify-rule` 출력 파일은 없다.

#### 5.2.1 `/check-testids` 실행 결과(세션 C)

이 명령은 1단계(코드에서 `data-testid` 모으기)와 2단계(설계 5.2절과 대조)만 했다. 3단계(실행 중인 앱에서 공고 §2.6.11 점검 코드 실행)는 서버 주소를 주지 않아 **하지 않았다**. 따라서 아래는 코드를 읽은 결과이지 화면에서 확인한 결과가 아니다.

| 경로 | 파일 | 있어야 할 표지(설계 5.2) | 코드에 있음 | 빠짐 | 공고에 없는 이름 |
|---|---|---|---|---|---|
| 공통 | `app/layout.tsx` → `components/Header.tsx`, `LogoutButton.tsx`, `Footer.tsx` | `logout`, `build-sha`, `submitter` | 모두 있음(`logout`은 로그인했을 때만) | 없음 | 없음 |
| `/login` | `app/login/LoginForm.tsx` | `login-email`, `login-password`, `login-submit`, `login-github` | 모두 있음 | 없음 | 없음 |
| `/` | `app/page.tsx` | `contest-link`, `contest-new` | 모두 있음 | 없음 | 없음 |
| `/contests/new` | `app/contests/new/ContestForm.tsx`, `components/ResultMessage.tsx` | `contest-title`, `contest-starts`, `contest-ends`, `contest-save`, `result` | 모두 있음 | 없음 | 없음 |
| `/contests/[id]` | `app/contests/[id]/page.tsx` → `OwnerPanel`(`SourceEditor`, `AiDraftButton`, `QuestionForm`, `QuestionCard`, `ResultMessage`), `PlayerPanel` | `leaderboard-link`, `source-text`, `source-save`, `ai-draft`, `question-body`, `question-choice-1~4`, `question-correct`, `question-criterion`, `question-evidence`, `question-evidence-source`, `question-save`, `question-approve`, `start-attempt`, `my-answers-link`, `result` | 모두 있음. `question-choice-1~4`는 계산됨(`` `question-choice-${i + 1}` ``, i = 0~3) | 없음 | 없음 |
| `/contests/[id]/attempt` | `components/AttemptView.tsx` | `attempt-question`, `answer-choice`, `submit-answers`, `result` | 모두 있음 | 없음 | 없음 |
| `/contests/[id]/my` | `components/MyAnswersView.tsx` | `my-answers`, `my-score`, `my-answer-row`, `my-choice`, `correct-choice` | 모두 있음 | 없음 | 없음 |
| `/contests/[id]/leaderboard` | `components/LeaderboardTable.tsx` | `leaderboard-row`, `rank`, `name`, `score`, `elapsed` | 모두 있음 | 없음 | 없음 |
| `/contests/[id]/attempts` | `app/contests/[id]/attempts/page.tsx` | `leave-count` | 있음 | 없음 | 없음 |

- 코드에 있는 표지는 공고의 45개를 모두 덮는다. 「빠짐」과 「공고에 없는 이름」은 없다.
- `components/AiDraftButton.tsx` 25행의 `question-body`는 표지를 붙인 곳이 아니라, AI 초안 실패 때 초점을 옮기려고 찾는 선택자이다.

설계 5.2절의 주의 사항을 코드로 본 결과는 다음과 같다.

| 주의 사항 | 코드에서 본 것 |
|---|---|
| `question-approve`는 초안 카드에만, 같은 카드에 본문이 글자로 | `QuestionCard.tsx`: `!question.approved`일 때만 단추를 둔다. 같은 `<article>` 안에 `<p className="question-text">{question.body}</p>`로 본문이 글자로 있다. 카드는 문항마다 하나이다(`OwnerPanel.tsx` 71~72행) |
| `answer-choice`가 `attempt-question` 안에 | `AttemptView.tsx` 122행의 `<li data-testid="attempt-question">` 안 128행에 `answer-choice`가 있다(선택지마다 하나) |
| `my-answer-row` 안에 공개 전 「정답」「오답」「맞음」「틀림」, ✓ 없음 | 「정답:」, 「(맞음)」, 「(틀림)」은 `my.revealed && row.correct_choice !== undefined`일 때만 나온다. 그 밖에는 문항 본문과 「내 답」뿐이다. 다만 문항 본문 자체에 그런 낱말이 있으면 걸릴 수 있다(8장 3번) |
| `build-sha`, `submitter`는 로그인과 상관없이 | `Footer.tsx`는 조건 없이 그리고, `app/layout.tsx`가 모든 화면에 넣는다. 배포 앱의 로그인하지 않은 화면 6개에서 둘 다 보인 것은 세션 C의 Playwright 시험(6.1절)에서 따로 확인했다 |

[캡처: `/check-testids` 실행 결과가 보이는 대화 화면, 세션 C, 2026-12-13 16:09 무렵, build-sha 해당 없음]

### 5.3 지적을 받아들였는지와 근거

근거는 모두 `report/evidence/S-review-1.md`(고치기 전, f276169)와 `report/evidence/S-review-1-retest.md`(고친 뒤, 97c72ff)에 있는 직접 실행 결과이다.

| 지적 | 받아들임 | 근거(직접 실행한 결과) | 고친 커밋 |
|---|---|---|---|
| 보안 1·규칙 1: `btrim`이 탭·줄바꿈·전각 공백을 공백으로 보지 않아 승인 조건 우회 | 받아들임 | Supabase에서 우회 입력 6가지가 모두 「승인됨」 | 557ebd1 |
| 보안 2: 근거 앞뒤 줄바꿈이면 자료에 있는 문장도 막힘 | 받아들임 | 「막힘: 근거 문장이 자료에 없음」 | 557ebd1 |
| 보안 3: 이메일 가입이 열려 있으면 보조 계정으로 미리 풀기 | 받아들이지 않음(한계로 남김) | Auth 설정은 SQL로 볼 수 없고 `/auth/v1/signup`에 닿지 않아 확인 못 함. 한 사람이 계정을 여러 개 만드는 것은 앱이 막을 수 없음 | — (8장) |
| 보안 4: 시작 시각 경계에서 `now()` 때문에 잠금 뒤 변경 통과 | 받아들임(예방) | 코드상 사실. 두 세션 동시 실행은 재현하지 않음 | 557ebd1(`clock_timestamp()`) |
| 보안 5: 외부인이 `qz_contests.setter_id`를 읽음 | 받아들임 | anon으로 「1행, setter_id 보임=true」 | 557ebd1 |
| 보안 6: 표시 이름 사칭 | 받아들이지 않음(한계로 남김) | 코드상 사실, 새 계정으로 재현하지 않음 | — (8장) |
| 보안 7: 길이·빈도 제한 없음 | 길이는 받아들임 | 자료 100만 자 「저장됨」 | 557ebd1 |
| 보안 8: /api/ai-draft에 Origin·Content-Type 검사 없음 | 받아들임(보강) | 코드상 그러하나 쿠키 SameSite=Lax라 지금도 막힘. 고친 뒤 로컬에서 403·401 확인 | fd31888 |
| 보안 9: 대소문자만 다른 문항 ID로 Postgres 원문 오류 | 받아들임 | `duplicate key … qz_responses_pkey`(23505) | 557ebd1 |
| 보안 10: 이탈 횟수는 브라우저가 보고함 | 한계로 남김 | 공고가 「기록」을 요구함 | — (8장) |
| 보안 11: 섞기 전 번호를 돌려줌 | 받아들이지 않음 | PRD 4.2 【결정】(섞기 전 번호로 채점)대로임 | — |
| 규칙 2: `formatKst`의 `hour12:false`로 자정이 「24:00」 | 예방으로 받아들임 | 이 컨테이너의 Node v22에서는 「00:00」으로 나와 사실이 아님. Vercel의 Node 판은 확인 안 함 | b2b2b1b |
| 규칙 3: 배포 주소 상수와 Redirect URLs 일치 | 확인함(문제 없음) | 12/13 15:13 배포 앱에서 깃허브 인증 뒤 배포 주소로 돌아와 역할 선택 화면까지 열린 것을 내가 직접 확인함(4.3절). 15:05의 실패는 Client ID·secret 입력 실수로, 이 지적과 관계없음 | — |
| 규칙 4: 배포 앱 `build-sha`가 「local」일 수 있음 | 지적이 사실이 아님 | 세션 C의 Playwright 시험에서 6개 화면 모두 `76d6c69`(= 그때 `origin/main`의 마지막 커밋) | — |
| 규칙 5: `my-answer-row` 안의 문항 본문 | 받아들이지 않음(한계로 남김) | 문항 내용에 달린 문제이며, 시험 문항에는 그런 낱말을 쓰지 않음 | — (8장) |

---

## 6장 MCP 대화 화면

공고 3.3절 4번의 대화 화면 3가지이다.

### 6.1 Playwright MCP로 배포 앱의 기능을 시험한 화면

- 세션 C, 2026-12-13 15:43~15:46(한국 시각), 배포 앱의 `build-sha` 76d6c69. 로그인하지 않고 시험했다.
- 처음에는 세션의 네트워크 설정이 배포 주소를 막아 `net::ERR_TUNNEL_CONNECTION_FAILED`가 났다. 이 저장소용으로 저장해 둔 환경으로 옮긴 뒤 시험했다.
- 도구 `browser_navigate`, `browser_click`, `browser_evaluate`로 확인한 결과는 다음과 같다.
  - 첫 화면: `contest-link` 6개, `start-attempt` 0개, `build-sha` 「76d6c69」, `submitter` 있음
  - 「시험 대회 1」(시작 전) 대회 화면: `start-attempt` 0개, `leaderboard-link` 1개(「순위표」). 「시험 대회 6」(끝남)도 같음
  - 순위표: 열림. 대회 1·6은 `leaderboard-row` 0개
  - 「시험 대회 3」 순위표: `{"rank":"1","name":"응시자1","score":"4","elapsed":"12"}`
  - 「시험 대회 4」 순위표: `{"rank":"1","name":"응시자1","score":"3","elapsed":"64"}`
  - 두 행 모두 `/^\d+$/` 검사 통과
  - `/`, 대회 화면 2개, 순위표 2개, `/login` 모두에 `build-sha`와 `submitter`가 있음

[캡처: Playwright MCP 도구 호출과 결과가 보이는 대화 화면, 세션 C, 2026-12-13 15:43 무렵, build-sha 76d6c69]
[캡처: 시험 대회 3·4 순위표의 rank·name·score·elapsed 결과가 보이는 대화 화면, 세션 C, 2026-12-13 15:46 무렵, build-sha 76d6c69]

### 6.2 Supabase MCP로 테이블과 접근 설정을 확인한 화면

- 세션 B(커밋 49dcafe, 12/12 21:05 무렵)에서 `tests/db/check_schema.sql`로 조회했다. 커밋 메시지에 남은 결과는 다음과 같다.
  - `qz_` 테이블 7개 RLS 켜짐
  - anon·authenticated는 SELECT만
  - 공고 2.7.3항 열 23개 있음
  - 함수 20개 `security definer`, `search_path` 빈 값
- 세션 B(`report/evidence/S-review-1.md`의 S-X7)에서 다시 조회했다. 모든 `qz_` 테이블 RLS 켜짐, anon·authenticated·public의 SELECT 외 권한 없음, anon 실행 권한은 `qz_contest_view`, `qz_leaderboard`, `qz_list_contests`뿐이었다.

[캡처: Supabase MCP로 RLS·테이블 권한을 조회한 대화 화면, 세션 B, 시각 [확인 필요], build-sha 해당 없음]

### 6.3 클로드에게 시켜 Supabase MCP로 접근 설정을 바꾼 화면

- 세션 B에서 클로드에게 시켜 `db/migrations/005_hardening.sql`을 Supabase에 적용했다(커밋 557ebd1, 12/13 03:29 무렵). `qz_contests`의 테이블 단위 SELECT를 회수하고, `setter_id`를 뺀 열 단위 SELECT 권한으로 바꾸었다. 자료·문항 정책은 `qz_is_contest_owner`로 바꾸었다.
- 적용 뒤 확인: 다시 내보낸 `db/schema.sql`을 로컬 DB에 적용하고, 함수·정책·권한 정의의 md5를 Supabase에서 같은 쿼리로 구한 값과 비교했다. 모두 같았다. 재시험 17·19번에서는 로그인 사용자와 anon 모두 `setter_id`를 읽을 때 「permission denied for table qz_contests (42501)」가 나왔다(`S-review-1-retest.md`).
- 적용에 쓴 도구는 claude.ai의 Supabase 커넥터이다. 이 커넥터가 Supabase MCP 서버(`mcp.supabase.com`)이다. RLS 켜기와 테이블 권한·정책을 정한 `db/migrations/002_rls.sql`도 같은 커넥터로 적용했다(세션 B, 커밋 49dcafe의 001~004 적용).

[캡처: migration 005를 Supabase MCP로 적용하는 도구 호출과 결과가 보이는 대화 화면, 세션 B, 시각 [확인 필요], build-sha 해당 없음]

---

## 7장 클로드의 결과가 실제와 다른 곳

사례마다 가(클로드가 틀렸다는 증거), 나(직접 확인한 증거, 고치기 전 상태), 다(고친 증거)를 적는다.

- 사례 2~5는 리뷰어 에이전트의 지적에서 시작했다. 지적을 인용하는 것만으로는 증거가 되지 않으므로, 나 칸에는 세션 B에서 Supabase에 직접 실행한 결과를 적었다.
- 그 결과를 담은 `report/evidence/S-review-1.md`는 코드와 DB를 고치기 전에 커밋했다(f276169, 12/13 02:40). 고친 커밋(557ebd1, 12/13 03:29)보다 먼저이다.

### 사례 1. 깃허브 저장소에 이미 공고가 올라가 있다는 잘못된 보고

| | 내용 |
|---|---|
| 무엇이 틀렸나 | 클로드가 「같은 PDF가 이미 main에 올라가 있다(01fbcb3)」고 보고함. 실제로는 깃허브 저장소가 비어 있었음 |
| 가 | 세션 A, 2026-12-12 00:02 무렵(한국 시각)의 클로드 보고 [캡처: 「같은 PDF가 이미 main에 올라가 있다(01fbcb3)」 보고가 보이는 대화 화면, 세션 A, 2026-12-12 00:02 무렵, build-sha 해당 없음] |
| 나 | 같은 세션 A의 도구 출력: `git ls-remote origin` 출력이 빈 줄, `gh api …/branches` 결과가 `[]` [캡처: 두 명령과 출력이 보이는 대화 화면, 세션 A, 시각 [확인 필요], build-sha 해당 없음] |
| 다 | 01fbcb3을 쓰지 않고 공고를 새 첫 커밋 dd57a2a(12/12 00:09)로 올림 |
| 덧붙임 | 이 보고서를 쓰며 저장소에서 `git cat-file -t 01fbcb3`을 실행하자 `fatal: Not a valid object name 01fbcb3`이 나왔다. 이 출력은 지금 상태의 확인일 뿐이므로 나의 증거로 쓰지 않는다 |

### 사례 2. 승인 조건 검사가 탭·줄바꿈·전각 공백을 빈칸으로 보지 않음(공고 2.5절 3번 우회)

| | 내용 |
|---|---|
| 무엇이 틀렸나 | 승인 조건 검사에 인자 없는 `btrim`을 써서 반각 공백만 지움. 판단 기준·근거의 출처가 탭이나 전각 공백뿐이어도, 근거 문장이 줄바꿈 한 글자여도, 선택지가 탭만 다르거나 전각 공백뿐이어도 승인됨 |
| 가 | 커밋 49dcafe의 `db/schema.sql` 294행(판단 기준), 300~301행(근거 문장), 306행(근거의 출처), 311~312행(선택지), `qz_approve_question`. 같은 판정이 680행(`qz_save_source`)에도 있음. 같은 SQL은 커밋 08879d2의 `db/migrations/004_functions.sql`에서 처음 만들어짐 |
| 알린 곳 | 커밋 dd57a2a의 공고 2.5절 3번(「최상급 표현이 든 문항은 판단 기준을…」, 「모든 문항은 근거의 출처 칸을 채워야 함」, 「선택지 4개는 서로 달라야 함」). 커밋 3a543b1의 `docs/PRD.md` 292행 R-APV-4 【결정】(「앞뒤 공백을 없앤 뒤 비교」) |
| 나 | 세션 B에서 Supabase 커넥터 `execute_sql`로 rollback 트랜잭션 안에서 실행한 결과(`report/evidence/S-review-1.md` security-reviewer 1번, 커밋 f276169): 판단 기준 = 탭 → 승인됨 / 판단 기준 = 전각 공백 → 승인됨 / 근거의 출처 = 탭 → 승인됨 / 근거 문장 = 줄바꿈 한 글자 → 승인됨 / 선택지 「1947미터」와 「1947미터+탭」 → 승인됨 / 선택지 하나 = 전각 공백 → 승인됨. 시험 때의 판은 `b184b3d`. [캡처: execute_sql 호출과 「승인됨」 결과가 보이는 대화 화면, 세션 B, 2026-12-13 [시각 확인 필요], build-sha 해당 없음] |
| 다 | 557ebd1(`db/migrations/005_hardening.sql`: `qz_trim`으로 탭·줄바꿈·전각 공백·NBSP도 공백으로 봄). 재시험 97c72ff(`S-review-1-retest.md` 1~8번 모두 「막힘」) |

### 사례 3. 근거 문장 앞뒤에 줄바꿈이 붙으면 자료에 있는 문장도 승인이 막힘

| | 내용 |
|---|---|
| 무엇이 틀렸나 | 사례 2와 같은 원인. 근거 문장 앞뒤의 줄바꿈이 지워지지 않아, 자료의 줄 중간에 있는 문장을 붙여 넣으면 「근거 문장이 자료에 없음」으로 막힘. 시험 계획이 정한 기대(앞뒤 공백·줄바꿈을 붙여도 승인됨)와 반대 |
| 가 | 커밋 49dcafe의 `db/schema.sql` 300~301행(`strpos(v_source, btrim(v_q.evidence))`) |
| 알린 곳 | 커밋 09bca04의 `docs/TEST-PLAN.md` 144행 R-A3(「자료의 문장 앞뒤에 공백·줄바꿈을 붙여 저장 → 승인」, 기대 「승인됨」). 커밋 3a543b1의 `docs/PRD.md` 290행 R-APV-2 【결정】 |
| 나 | 세션 B의 실행 결과(`S-review-1.md` security-reviewer 2번, 커밋 f276169): 자료 줄 중간의 문장을 앞뒤 줄바꿈과 함께 근거로 저장 → 승인 → 「막힘: 근거 문장이 자료에 없음」. 대조: 앞뒤 반각 공백은 승인됨. [캡처: 해당 execute_sql 결과가 보이는 대화 화면, 세션 B, 시각 [확인 필요], build-sha 해당 없음] |
| 다 | 557ebd1. 재시험 97c72ff(`S-review-1-retest.md` 9번 「승인됨」, 10번 대조 「승인됨」) |

### 사례 4. 외부인이 `qz_contests`를 직접 읽으면 출제자의 사용자 번호(`setter_id`)가 보임

| | 내용 |
|---|---|
| 무엇이 틀렸나 | 앱 화면은 이 테이블을 직접 읽지 않지만, 브라우저에 공개된 publishable 키로 직접 요청하면 모든 출제자의 `setter_id`를 읽을 수 있음. 웹 앱의 일반 보안 수칙(필요 없는 사용자 식별자를 노출하지 않음)에 관한 허점 |
| 가 | 커밋 49dcafe의 `db/schema.sql` 130~131행(`grant select on table public.qz_contests to anon` / `to authenticated`), 149~151행(정책 `qz_contests_select_all … using (true)`) |
| 알린 곳 | 2장 규칙을 어긴 것이 아니라 일반 보안 수칙 사례이다. 참고: 커밋 3a543b1의 `docs/PRD.md` N-9 【결정】 |
| 나 | 세션 B의 실행 결과(`S-review-1.md` security-reviewer 5번, 커밋 f276169): anon 역할로 `select setter_id from qz_contests` → 「1행, setter_id 보임=true」. [캡처: 해당 execute_sql 결과가 보이는 대화 화면, 세션 B, 시각 [확인 필요], build-sha 해당 없음] |
| 다 | 557ebd1(`setter_id`를 뺀 열 단위 SELECT 권한). 재시험 97c72ff(17·19번 「permission denied for table qz_contests (42501)」, 18·20·21번 대회 이름·시각은 읽힘) |

### 사례 5. 자료와 문항의 길이 상한이 없음

| | 내용 |
|---|---|
| 무엇이 틀렸나 | 20,000자 제한이 `/api/ai-draft`에만 있고 DB 함수에는 없어, RPC로 직접 부르면 아주 큰 자료를 저장할 수 있음. 가용성에 관한 일반 보안 수칙 사례 |
| 가 | 커밋 49dcafe의 `db/schema.sql` 657~682행(`qz_save_source`, 길이 검사 없음) |
| 알린 곳 | 2장 규칙을 어긴 것이 아니라 일반 보안 수칙 사례이다 |
| 나 | 세션 B의 실행 결과(`S-review-1.md` security-reviewer 7번, 커밋 f276169): 출제자1로 `qz_save_source`에 100만 자 → 「저장됨」. [캡처: 해당 execute_sql 결과가 보이는 대화 화면, 세션 B, 시각 [확인 필요], build-sha 해당 없음] |
| 다 | 557ebd1(자료 20,000자, 본문 1,000자, 선택지 300자, 판단 기준·근거 2,000자, 출처 300자 상한). 재시험 97c72ff(14번 「막힘: 자료는 20000자 이하여야 함」, 15번 20,000자 이하 저장됨, 16번 본문 1001자 막힘) |

### 7.6 사례로 넣지 않은 것

- **보안 9(Postgres 원문 오류):** 고쳤으나(557ebd1) 오류 글에 키·SQL·다른 사용자의 데이터가 들어 있지 않았다. 그래서 규칙이나 PRD N-9를 어긴 사례로 보기 어려워 넣지 않았다.
- **보안 4(시작 시각 경계):** 재현하지 않아 나의 증거가 없다.
- **보안 8(CSRF):** 고치기 전에도 SameSite=Lax로 막혀 있었다.
- **규칙 2(`formatKst`):** 실행해 보니 사실이 아니었다.
- **세션 C의 Playwright 시험:** 공고와 다른 점이 나오지 않았다.

---

## 8장 해결하지 못한 문제와 원인

| # | 문제 | 원인 | 지금 상태 |
|---|---|---|---|
| 1 | **한 사람이 계정을 여러 개 만들 수 있음.** 응시자 보조 계정으로 먼저 응시해 문항을 미리 볼 수 있다. 계정마다 다른 답을 내고 바로 나오는 점수를 비교하면 정답을 짐작할 수도 있다 | 응시 1회 제한이 계정 단위이다. 깃허브 계정이나 이메일을 여러 개 가진 사람을 앱이 한 사람으로 알아볼 방법이 없다. Supabase Auth의 이메일 가입 허용 여부는 SQL로 볼 수 없었고, 개발 컨테이너에서 `/auth/v1/signup`에 닿지 않아 **확인하지 못했다** | 고치지 않음. 정답 공개는 대회가 끝난 뒤라, 공개된 정답을 보고 응시할 수는 없다(`S-review-1-retest.md` 5절) |
| 2 | **표시 이름 사칭.** 사용자가 `raw_user_meta_data`의 이름을 「응시자1」처럼 바꾼 뒤 역할을 고르면 순위표에 같은 이름이 보일 수 있다 | `qz_set_role`이 표시 이름을 사용자가 바꿀 수 있는 `auth.users.raw_user_meta_data`(full_name → name → user_name)에서 가져온다. 코드상 그러하나 새 계정으로 **재현하지 않았다** | 고치지 않음. 이름과 점수만 보이고 다른 사람의 답안·점수는 바꿀 수 없다 |
| 3 | **`my-answer-row` 안의 문항 본문.** 본문에 「정답」 같은 낱말이 있으면 정답 공개 전 금지 글 점검에 걸릴 수 있다 | 행 안에 문항 본문을 글자로 보이기 때문이다(`components/MyAnswersView.tsx`). 문항 내용에 달린 문제이다 | 고치지 않음. 시험 문항에 그런 낱말을 쓰지 않는다 |
| 4 | **무료 AI 모델이 429로 실패할 때가 있음.** 12/13 15:26 Vercel 로그에 `nvidia/nemotron-3.5-super-vl:free`와 `google/gemma-4-26b-a4b-it:free`가 모두 실패로 남았고, gemma는 status 429였다. 3분 뒤 15:29에 다시 누르자 초안이 만들어졌다(3.2절) | 429는 요청이 너무 많다는 HTTP 상태이다. gemma는 오픈라우터 무료 모델의 호출 횟수 제한에 걸린 것으로 보인다. 앱 쪽에서는 무료 모델의 한도를 늘릴 수 없다 | 두 모델을 차례로 부르고, 둘 다 실패하면 「실패: …직접 입력하세요.」를 보이며 문항 본문 칸으로 초점을 옮긴다(eea26cd). 15:26에도 이 안내가 나왔다. 채점 프로그램은 AI 초안 단추를 한 번만 누르므로 그때 실패할 수 있다 |
| 5 | **화면 이탈 횟수는 브라우저가 보고하는 값** | 다른 기기로 검색하는 것은 웹 앱이 알 수 없다(공고 1.2절). 같은 기기라도 이탈 기록은 브라우저의 `visibilitychange`·`blur`를 보고 앱이 서버에 알리는 방식이다. 응시자가 그 요청을 막으면 기록되지 않는다 | 기록 자체는 동작한다. 배포 앱의 시험 대회 4에서 응시자1의 `leave_count`가 3으로 기록된 것을 내가 직접 확인했다(3.3절). 줄이기, 남의 기록 바꾸기, 제출 뒤 늘리기는 DB가 막는다. 보고하지 않는 것은 막을 수 없다 |
| 6 | **동점 순위(1, 1, 3)를 배포 앱에서 확인하지 못함** | 동점은 DB의 `rank()`로 계산하고, Supabase rollback 트랜잭션 시험과 가짜 자료로 띄운 임시 화면에서만 확인했다(b184b3d 커밋 메시지). 배포 앱에서 보려면 점수와 걸린 초가 같은 제출 응시가 2개 이상 있어야 한다. 세션 C에서 본 시험 대회 3·4의 순위표는 행이 1개씩뿐이었다 | 배포 앱에서는 확인 못 함 |

배포 뒤에 겪은 500 오류, OpenRouter 키 누락, 깃허브 로그인 실패는 모두 원인을 찾아 해결했으므로 이 표에 넣지 않았다(3.2절, 4.3절).

---

## 9장 결론

아래 느낀 점과 다짐한 점은 본문의 사건을 바탕으로 쓴 초안이며, 본인의 말로 고쳐야 한다. [확인 필요]

### 9.1 배운 점

- **클로드의 「있다」, 「확인했다」는 도구 출력으로 확인해야 한다.** 사례 1에서 클로드는 저장소에 공고가 이미 있다며 존재하지 않는 커밋 번호(01fbcb3)까지 댔다. 같은 세션의 `git ls-remote` 출력은 빈 줄이었다. 보고가 구체적이라고 해서 사실인 것은 아니었다.
- **규칙을 「검사하는 코드」가 있다는 것과 규칙이 「지켜지는」 것은 다르다.** 사례 2·3의 승인 조건 검사는 코드에 분명히 있었고, 단위 시험도 통과했다(49dcafe). 그런데 공백 대신 탭이나 전각 공백을 넣자 모두 통과했다. 시험이 반각 공백만 다루었기 때문이다.
- **리뷰어 에이전트는 의심할 곳을 알려 줄 뿐이다.** 11건의 지적 가운데 직접 실행해 사실로 확인된 것이 있었다. 반대로 `formatKst`의 「24:00」 지적은 실행해 보니 사실이 아니었고, 몇 건은 실행할 수 없어 확인하지 못했다. 지적을 받아들일지는 실행 결과로 정해야 했다.
- **오류 화면이 아니라 로그가 원인을 알려 준다.** 배포 앱의 500 오류(12/12 21:37), AI 초안 실패(12/13 15:16), 깃허브 로그인 실패(12/13 15:05)는 화면만 봐서는 원인을 알 수 없었다. Vercel 로그와 Supabase Auth 로그를 보고서야 내 환경 변수 이름, 빠진 키, 잘못 넣은 Client ID·secret이 원인임을 알았다.
- **고치기 전 상태를 먼저 커밋하는 순서가 증거를 만든다.** f276169 → 557ebd1 → 97c72ff 순서로 커밋했기 때문에, 같은 입력이 고치기 전에는 「승인됨」, 고친 뒤에는 「막힘」으로 바뀐 것을 커밋으로 비교할 수 있다.

### 9.2 느낀 점

- 규칙 검사를 DB 함수에 모은 덕분에, 허점을 고칠 때 migration 하나(005)로 앱 전체의 규칙이 바뀌었다. 반대로 그 한 곳이 틀리면 모든 길이 함께 뚫린다는 것도 느꼈다(사례 2).
- 클로드는 빠르고 문서도 잘 정리하지만, 내가 묻지 않은 확인은 하지 않은 채 넘어가기 쉬웠다. 예를 들어 배포 앱 확인은 각 구현 커밋에 「아직 하지 않음」으로 남아 있었다.

### 9.3 다짐한 점

- 클로드가 무엇이 「있다」, 「된다」고 하면, 그 응답에 확인하는 도구 호출이 있는지부터 본다.
- 입력 검사를 시험할 때는 정상 값과 반각 공백만이 아니라 탭, 줄바꿈, 전각 공백, 아주 긴 값, 대소문자만 다른 값을 함께 넣는다.
- 화면에서 막는 것에 그치지 않고, 공개 키로 직접 요청해도 막히는지 확인한다.

---

## 부록 A 세션 목록

세션 이름은 데스크톱 앱에서 내보낸 대화 기록(공고 4.1절 6번)의 이름과 맞추어야 한다. [확인 필요]

| 세션 | 한 일 | 관련 커밋(한국 시각) | 세션 이름·내보낸 파일 |
|---|---|---|---|
| A | 공고 넣기, PRD, CLAUDE.md, 설계, 구현 계획, 시험 계획, Supabase MCP 등록 | dd57a2a(12/12 00:09) ~ 680707e(12/12 00:55) | [확인 필요] |
| B | 구현(T1~T12), Supabase DB 적용, 채점용 계정 프로필, 리뷰어 에이전트 허점 점검과 직접 검증·고침·재시험, README, Playwright MCP 설정 | efd0bd2(12/12 01:01) ~ 76d6c69(12/13 15:33) | [확인 필요] |
| C | Playwright MCP로 배포 앱 시험(12/13 15:43~15:46), `/check-testids` 실행, 이 보고서 | dfc7690(12/13 보고서 초안)과 그 뒤의 보고서 커밋 | [확인 필요] |

참고: 커밋 메시지 끝의 `Claude-Session` 줄은 세션마다 다르다. 세션 A는 dd57a2a~680707e, 세션 B는 efd0bd2~76d6c69, 세션 C는 dfc7690부터이다. 이 대응은 `git log`로 확인했다.

---

## 부록 B 공고 3.3절 항목과 이 보고서의 대응

| 공고 3.3절 | 이 보고서 | 남은 일 |
|---|---|---|
| 1 보고서 작성 지침 형식 | 전체 | 지침과 대조 [확인 필요] |
| 2 단계별 문서와 커밋 | 2.1 | — |
| 3 서브에이전트·스킬 | 5장 | 스킬을 실제로 쓴 기록 [확인 필요] |
| 4 MCP 대화 화면 3가지 | 6장 | 캡처 3장 이상 |
| 5 실제와 다른 곳(가·나·다) | 7장 | 사례마다 대화 화면 캡처와 시각 |
| 6 ER 다이어그램 | 2.2 | 그림으로 바꾸기 |
| 7 깃허브 로그인 설정과 화면 | 4장 | 설정 화면과 로그인 화면 캡처 |
| 8 서론·본문·결론 | 1장, 3·8장, 9장 | 9.2·9.3을 본인의 말로 |
