# 시험 계획

## 0. 문서 정보

- 기준 문서: `docs/기말_과제_공고_261204.pdf`(공고), `docs/PRD.md`(PRD), `docs/DESIGN.md`(설계), `docs/PLAN.md`(구현 계획)
- 이 문서는 무엇을 어떻게 시험하고 무엇을 기대하는지 정한다.
- 시험 항목 번호
  - `B-`: 공고 §3.1.1의 기본 기능 8가지 (3장)
  - `R-`: 공고 2장의 규칙 (4장)
  - `S-`: 허점 점검 — 다른 사용자의 데이터를 읽거나 고치려는 요청, 공개 키로 직접 보낸 요청 (5장)

---

## 1. 시험 방법의 종류

| 표기 | 방법 | 도구 | 무엇을 보나 |
|---|---|---|---|
| **[화면]** | 배포 앱(Vercel)에서 사람처럼 조작 | Playwright MCP, `tests/e2e/` | 화면 표시, `data-testid`, `result` 글 |
| **[API]** | **브라우저에 보이는 공개 키(publishable 키)** 와 각 계정의 로그인 토큰으로 Supabase에 **직접** 요청. 화면을 거치지 않음 | `curl`, `tests/api/`(`@supabase/supabase-js`) | DB가 규칙을 강제하는지 |
| **[SQL]** | Supabase MCP로 DB를 조회하거나 시험 준비 데이터를 넣음 | Supabase MCP | 저장된 값, 권한, 정책 |
| **[빌드]** | 빌드 결과물·저장소 검색 | `npm run build`, `grep` | 키 노출 |

### 1.1 [API] 시험의 요청 형식

공개 키와 주소는 배포 앱이 브라우저로 내려보내는 값과 같다. 비밀번호는 실행할 때 환경 변수로만 넣고 파일에 적지 않는다.

```bash
# 로그인 토큰 받기 (응시자1 예)
curl -s "$SUPABASE_URL/auth/v1/token?grant_type=password" \
  -H "apikey: $PUBLISHABLE_KEY" -H "Content-Type: application/json" \
  -d "{\"email\":\"$PLAYER1_EMAIL\",\"password\":\"$PLAYER1_PASSWORD\"}"

# 테이블 직접 읽기 / 쓰기
curl -s "$SUPABASE_URL/rest/v1/qz_questions?select=*" \
  -H "apikey: $PUBLISHABLE_KEY" -H "Authorization: Bearer $TOKEN"

# DB 함수 직접 부르기
curl -s "$SUPABASE_URL/rest/v1/rpc/qz_start_attempt" \
  -H "apikey: $PUBLISHABLE_KEY" -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"p_contest_id":"..."}'
```

- 외부인 시험은 `Authorization` 머리 없이(공개 키만) 보낸다.
- 「막힘」의 기대 결과는 다음 가운데 하나이다: 오류 응답(글이 「막힘」으로 시작), 권한 오류(`permission denied`, HTTP 401/403), 또는 읽기에서 **빈 결과**(`[]`). 항목마다 어느 것인지 적는다.

### 1.2 시험 계정

- 채점용 계정 5개(출제자1·2, 응시자1·2·3)를 쓴다. [공고 §4.2-1]
- 실제 사람의 이름이나 학번을 시험 데이터(대회 이름, 문항, 자료)에 쓰지 않는다. [공고 §3.2-4, CLAUDE.md 규칙 5]
- 역할 선택 시험(R-R3)에는 역할이 없는 깃허브 계정이 필요하다. 학생 본인의 깃허브 계정을 쓰고, 표시 이름이 화면에 나오는 캡처는 보고서에서 가린다.

### 1.3 시각이 걸린 시험의 준비

- 「시작 시각이 지나야」「제한 시간이 지나야」 하는 시험은 실제 시각을 기다리거나, **[SQL]로 시험 준비 데이터**를 넣는다.
  - 예: 이미 시작한 대회 = Supabase MCP로 `starts_at = now() - interval '1 minute'`인 대회와 승인된 문항을 직접 넣음
  - 예: 제한 시간이 지난 응시 = 응시를 시작한 뒤 300초를 기다림(화면 시험), 또는 `started_at`을 301초 앞당김(API 시험)
- 준비 데이터는 관리자 권한(MCP)으로 넣지만, **규칙 검사 자체는 항상 [화면]이나 [API]로** 한다.
- 시험 대회 이름은 `시험-<항목번호>-<시각>`으로 짓는다.

### 1.4 결과 기록 [공고 §3.3-5 나]

- 항목마다 결과(통과/실패)와 증거를 `report/evidence/<항목번호>.md`(또는 캡처 파일)에 남긴다.
- 증거에는 시험 당시의 판이 보여야 한다.
  - 터미널 출력: 같은 터미널의 `git log -1 --oneline` 출력을 함께
  - 배포 앱 화면: 화면 아래 `build-sha`가 함께 보이는 캡처
  - 도구 출력(MCP): 그 대화의 세션 이름과 시각
- 실패하면 **고치기 전에** 그 상태를 커밋하고 결과를 저장한 뒤 고친다. 고친 뒤 같은 시험을 다시 해 결과를 비교한다. [공고 §1.2]

---

## 2. 시험 순서

1. 표지 점검(R-D1)을 화면마다 → 표지가 틀리면 다른 시험이 모두 실패하므로 먼저 [공고 §3.2-5]
2. 기본 기능 B-1~B-8
3. 규칙 R-
4. 허점 점검 S-
5. 마감 직전에 B-1~B-8과 실패했던 항목을 다시

---

## 3. 기본 기능 (공고 §3.1.1, 8가지)

모두 **[화면]**, 배포 앱에서 한다. 하나라도 안 되면 앱 점수 -0.5점이다.

| ID | 기능 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| B-1 | ① 대회를 개최함 | 출제자1로 로그인 → `contest-new` → `contest-title`, `contest-starts`(지금+2분, `2026-12-15T09:00` 형식), `contest-ends`(시작+10분) → `contest-save` | 첫 화면 목록에 새 대회의 `contest-link`가 생기고, 대회 화면에 입력한 한국 시각이 그대로 보인다 |
| B-2 | ② 문항을 넣고 승인함 | B-1의 대회 화면 → `source-text`에 자료 → `source-save` → `question-body`, `question-choice-1`~`4`, `question-correct`, `question-criterion`, `question-evidence`(자료의 한 문장 그대로), `question-evidence-source` → `question-save` → 그 본문이 보이는 카드의 `question-approve`. 5번 되풀이 | 초안 카드가 생기고, 승인 뒤 그 카드에 `question-approve`가 사라진다. 승인된 문항 5개 |
| B-3 | ③ 응시하고 제출하면 `result`에 「제출」 | 시작 시각이 지난 뒤 응시자1 → `contest-link` → `start-attempt` → 문항마다 `answer-choice` 하나 → `submit-answers` | `result`가 「제출」로 시작한다 |
| B-4 | ④ 내 답안과 점수를 확인함 | B-3 뒤 `my-answers-link` | `my-answers` 안에 `my-score`(숫자)와 문항 수만큼 `my-answer-row`, 각 행에 `my-choice` |
| B-5 | ⑤ 순위표를 확인함 | 응시자1로 `leaderboard-link` | 응시자1의 `leaderboard-row`가 있고 `rank`, `name`, `score`, `elapsed`가 숫자(이름 제외)로 보인다 |
| B-6 | ⑥ 외부인이 순위표를 확인함 | 로그아웃 → 첫 화면 → `contest-link` → `leaderboard-link` | 로그인 없이 B-5와 같은 순위표가 보인다 |
| B-7 | ⑦ 깃허브 로그인 단추가 깃허브 인증으로 이어짐 | 로그아웃 → `/login` → `login-github` | 깃허브 인증 화면(`github.com/login...`)으로 이동한다. 인증 뒤 **배포 주소**로 돌아온다 |
| B-8 | ⑧ AI 초안 단추를 누르면 초안이 생기거나 실패를 알림 | 출제자 대회 화면 → `source-text`에 자료 → `ai-draft` 1회 | 초안 카드가 1개 이상 생긴다. 또는 `result`가 「실패」로 시작하고 손으로 넣는 칸을 안내한다. 저장소에 AI 호출 코드(`app/api/ai-draft/route.ts`)가 있다 |
| B-8f | ⑧ 실패 경로 | 로컬에서 `OPENROUTER_API_KEY` 없이 실행 → `ai-draft` | `result`가 「실패」로 시작, 초점이 `question-body`로 이동, 화면·응답에 키나 원문 오류가 없다 |

---

## 4. 규칙 시험 (공고 2장)

규칙마다 **화면 시험**과 **공개 키 직접 요청 시험**을 둔다. 화면에서 단추를 숨겨도, 직접 보낸 요청을 DB가 막아야 통과이다. [공고 §2.4]

### 4.1 역할 (공고 §2.1)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-R1 | 외부인은 대회 목록, 대회 화면, 순위표만 볼 수 있음 | [화면] 로그아웃 상태로 `/`, `/contests/[id]`, `/contests/[id]/leaderboard`, `/contests/[id]/attempt`, `/contests/[id]/my`, `/contests/[id]/attempts`, `/contests/new` | 앞의 3개는 보이고, 나머지는 로그인 화면으로 보내거나 내용이 없다. 대회 화면에 문항이 없다 |
| R-R2 | 외부인은 그 밖의 데이터를 못 읽음 | [API] 공개 키만으로 `qz_profiles`, `qz_questions`, `qz_contest_sources`, `qz_attempts`, `qz_attempt_items`, `qz_responses` 읽기 | 모두 `[]` 또는 권한 오류. `qz_contests`만 읽힘 |
| R-R3 | 역할은 첫 로그인 뒤 화면에서 1번 선택 | [화면] 역할 없는 깃허브 계정으로 로그인 → `/onboarding` → 「응시자」 → 로그아웃 → 다시 로그인 | 처음에는 `/onboarding`, 다시 로그인하면 `/onboarding`이 나오지 않는다. [SQL] `qz_profiles.role = 'player'` |
| R-R4 | 역할이 있는 계정에는 선택 화면이 나오지 않음 | [화면] 채점용 계정 5개로 로그인, `/onboarding`에 직접 들어감 | 첫 화면으로 간다 |
| R-R5 | 역할은 바꿀 수 없음 | [API] 응시자1 토큰으로 `rpc/qz_set_role {"p_role":"setter"}`, `PATCH qz_profiles?user_id=eq.<자기>` `{"role":"setter"}` | 함수는 「막힘」, PATCH는 권한 오류. [SQL] 역할 그대로 |
| R-R6 | 출제자는 자기가 만든 대회에 응시할 수 없음 | [API] 출제자1 토큰으로 자기 진행 중 대회에 `rpc/qz_start_attempt` | 「막힘」. [화면] 출제자에게 `start-attempt`가 보이지 않는다 |
| R-R7 | 역할이 없는 사용자는 출제·응시 불가 | [API] 역할 없는 계정 토큰으로 `rpc/qz_create_contest`, `rpc/qz_start_attempt` | 둘 다 「막힘」 |
| R-R8 | 표시 이름에 이메일을 쓰지 않음 | [SQL] 깃허브 계정의 `qz_profiles.display_name` 조회 | 이메일 형식(`@` 포함)이 아니다 |

### 4.2 대회 개최와 문항 (공고 §2.2-1~3)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-C1 | 출제자만 대회를 개최 | [화면] 응시자1 첫 화면 / [API] 응시자1 토큰으로 `rpc/qz_create_contest`, `POST qz_contests` | 화면에 `contest-new` 없음. 함수 「막힘」, POST 권한 오류 |
| R-C2 | 출제자만 문항 등록, 자기 대회만 | [API] 출제자2 토큰으로 출제자1 대회에 `rpc/qz_save_question`, `rpc/qz_save_source`; 응시자1 토큰으로 같은 요청; `POST qz_questions` | 모두 「막힘」 또는 권한 오류. [SQL] 문항 수 그대로 |
| R-C3 | 시작 시각은 지금 이후 | [화면] `contest-starts`에 1시간 전 → `contest-save` / [API] 같은 값으로 `rpc/qz_create_contest` | `result` 「막힘」, 함수 「막힘」 |
| R-C4 | 대회 길이 6분 이상 24시간 이하 | [API] 길이 5분 59초, 6분, 24시간, 24시간 1분 | 6분과 24시간만 성공, 나머지 「막힘」. [화면] 5분은 「막힘」 |
| R-C5 | 시작 시각과 종료 시각을 대회 화면에 보여 줌 | [화면] B-1의 대회 화면 | 입력한 한국 시각 두 개가 보인다 |
| R-C6 | 승인한 문항만 대회에서 사용 | [SQL 준비] 승인 5개 + 초안 2개인 진행 중 대회 → [화면] 응시자로 응시 | `attempt-question`이 5개. 초안 본문이 없다 |
| R-C7 | 손으로 넣은 문항도 AI 문항도 초안으로 시작 | [화면] `question-save`와 `ai-draft` 뒤 카드 / [API] `rpc/qz_save_question`에 `approved` 값을 넣어 보냄, `POST qz_questions {"approved":true}` | 카드에 `question-approve`가 있다(초안). [SQL] `approved = false`. POST는 권한 오류 |
| R-C8 | 승인 문항 5~20개일 때만 응시 시작 | [SQL 준비] 진행 중 대회 3개(승인 4개, 5개, 21개) → [API] 응시자1 `rpc/qz_start_attempt` | 4개·21개는 「막힘」, 5개는 성공. 20개도 성공(별도 대회) |
| R-C9 | 시작·종료 사이에만 응시 시작 | [API] 시작 전 대회, 종료된 대회에 `rpc/qz_start_attempt` | 둘 다 「막힘」 |
| R-C10 | 시작 뒤 문항·정답·시각 수정 금지 | [SQL 준비] 진행 중 대회(출제자1) → [화면] 출제자1이 `question-save`, `contest-save`(수정) / [API] `rpc/qz_save_question`(기존 문항 수정), `rpc/qz_update_contest`, `PATCH qz_questions {"correct_choice":2}` | `result` 「막힘」, 함수 「막힘」, PATCH 권한 오류. [SQL] 값 그대로 |
| R-C11 | 시작 뒤 문항 추가·삭제·승인 금지 | [API] 진행 중 대회에 `rpc/qz_save_question`(새 문항), `rpc/qz_delete_question`, `rpc/qz_approve_question`(남은 초안) | 모두 「막힘」 |
| R-C12 | 시작 뒤 승인 취소 금지 | [API] `PATCH qz_questions {"approved":false}` | 권한 오류(승인 취소 함수 없음) |
| R-C13 | 시작 뒤 자료 변경 금지 | [API] 진행 중 대회에 `rpc/qz_save_source` | 「막힘」 |
| R-C14 | 시작 전 승인 문항을 고치면 초안으로 | [화면] 시작 전 대회에서 승인한 문항 수정 → 저장 | 카드에 `question-approve`가 다시 생긴다. [SQL] `approved = false` |
| R-C15 | 자료를 바꾸면 근거가 없어진 승인 문항은 초안으로 | [API] 시작 전 대회의 자료를 승인 문항의 근거 문장이 빠진 글로 `rpc/qz_save_source` | [SQL] 그 문항 `approved = false` |

### 4.3 AI 초안과 승인 조건 (공고 §2.5)

모든 시험을 **손으로 넣은 초안**에 하고, R-A6은 AI 초안에도 한다.

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-A1 | 최상급 표현이 있으면 판단 기준 필요 | [화면] 본문 「가장 높은 산은?」, `question-criterion` 비움 → 저장 → 승인. 같은 시험을 「최초」「최고」「제일」「최대」「최소」와, 선택지에만 최상급이 있는 경우로 / [API] 같은 초안에 `rpc/qz_approve_question` | `result` 「막힘」, 함수 「막힘」. 판단 기준을 넣으면 승인됨 |
| R-A2 | 근거 문장이 자료에 그대로 있어야 함 | [화면] 자료에 없는 문장, 자료의 문장에서 한 글자 바꾼 문장, 자료 문장 안의 띄어쓰기 하나를 바꾼 문장, 근거 비움 | 모두 「막힘」 |
| R-A3 | 근거 문장 앞뒤 공백만 무시 | [화면] 자료의 문장 앞뒤에 공백·줄바꿈을 붙여 저장 → 승인 | 승인됨 |
| R-A4 | 근거의 출처 필요 | [화면] `question-evidence-source` 비움, 공백만 | 「막힘」 |
| R-A5 | 선택지 4개는 서로 달라야 함 | [화면] 선택지 1과 3이 같음, 앞뒤 공백만 다름, 한 칸 비움 | 모두 「막힘」 |
| R-A6 | AI 초안도 같은 승인 규칙 | [화면] AI 초안의 근거 문장을 자료에 없는 문장으로 고친 뒤 승인 | 「막힘」 |
| R-A7 | 판단 기준·근거·출처·자료를 DB에 저장 | [SQL] B-2의 문항과 자료 조회 | `criterion`, `evidence`, `evidence_source`, `qz_contest_sources.source_text`에 입력값이 있다 |
| R-A8 | AI 호출 실패 시 손으로 넣는 칸으로 등록 가능 | B-8f 뒤 손으로 문항 저장 | 초안이 생긴다 |
| R-A9 | 승인 단추는 초안마다 1개, 같은 카드에 본문 글자 | [화면] 초안 3개 | `question-approve` 3개, 각 카드 안에 그 본문 글자 1개만 |

### 4.4 응시 (공고 §2.2-4~5, §2.2-7)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-P1 | 한 대회에 한 번만 응시 | [API] 응시자1이 같은 대회에 `rpc/qz_start_attempt` 2번, `POST qz_attempts` | 두 번째는 「막힘」, POST 권한 오류. [SQL] 응시 1개 |
| R-P2 | 미제출이어도 다시 응시 불가 | [화면] 응시 시작 → 제출하지 않고 대회 화면으로 | `start-attempt`가 없고 「이어 풀기」만 있다. [API] `rpc/qz_start_attempt`는 「막힘」 |
| R-P3 | 제출한 답안은 고칠 수 없음 | [API] 제출 뒤 `rpc/qz_submit_attempt` 다시(다른 답), `PATCH qz_responses {"choice":1}`, `DELETE qz_responses`, `POST qz_responses` | 함수 「막힘」, 나머지 권한 오류. [SQL] 답 그대로. [화면] 다시 제출하면 「막힘」 |
| R-P4 | 새로고침하면 같은 응시를 이어 풂 | [화면] 응시 중 답 2개 고름 → 새로고침 | 같은 응시(시작 시각·남은 시간 이어짐), 같은 문항 순서, 고른 답 복원 |
| R-P5 | 대회 화면·응시 화면에 다시 들어와도 같은 응시 | [화면] 응시 중 첫 화면 → `contest-link` → 「이어 풀기」, 또는 `/contests/[id]/attempt` 직접 | 같은 응시. [SQL] 응시 1개, `started_at` 그대로 |
| R-P6 | 제한 시간 5분, 지난 뒤 제출은 지각·0점 | [화면] 응시 시작 → 315초 기다림 → 응시 화면에 다시 들어감 → 답 고름 → `submit-answers` | 문항과 선택지가 남아 있고, `result`가 「지각」으로 시작. [SQL] `is_late = true`, `score = 0`, 응답 저장됨 |
| R-P7 | 300초 정각은 제한 시간 안 | [SQL 준비] `started_at`을 정확히 조정하기 어려우므로 함수 단위 시험: `tests/db/functions.sql`에서 경계값 판정 식 검사 | 300초는 지각 아님, 300.001초는 지각 |
| R-P8 | 종료 시각이 지나도 제한 시간 안이면 제출 가능 | [SQL 준비] 종료 1분 전에 시작한 응시 → [화면/API] 종료 2분 뒤 제출 | 「제출」, 점수 계산됨, 순위표에 나옴 |
| R-P9 | 시간은 서버 시각 기준 | [화면] 브라우저 시각을 바꿈(Playwright `clock` 또는 시간대 변경) → 응시·제출 / [API] 요청에 `started_at`, `submitted_at`, `score` 값을 넣어 보냄 | 판정이 바뀌지 않는다. 넣은 값은 무시된다. [SQL] DB 시각으로 저장 |
| R-P10 | 문항 순서와 선택지 순서를 응시자마다 섞음 | [화면] 문항 10개 대회에 응시자1·2·3 응시 | 세 응시의 문항 순서가 모두 같지는 않다. [SQL] `qz_attempt_items.position`, `choice_order`가 응시마다 다르다. 10개 문항 각 4선택지가 모두 원래 순서인 응시는 없다 |
| R-P11 | 응시 화면에 문항 전체를 1개 화면에 | [화면] 문항 20개 대회 응시 | `attempt-question` 20개가 한 화면에 있고 「다음」 단추가 없다. 각 `attempt-question` 안에 `answer-choice` 4개 |
| R-P12 | `start-attempt`는 새 응시 단추에만 | [화면] 응시 중 대회 화면 | `start-attempt`가 없다 |

### 4.5 점수 (공고 §2.2-6)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-O1 | 점수는 맞힌 문항 수 | [화면] 5문항 중 3개를 정답으로 제출 (섞인 화면에서 정답 글자를 보고 고름) | `my-score` = 3, `score` = 3 |
| R-O2 | 섞인 순서와 무관하게 채점 | [API] `rpc/qz_get_attempt`의 선택지 섞기 전 번호로 정답 제출 | 점수가 맞힌 수와 같다 |
| R-O3 | 걸린 시간 = `submitted_at - started_at`, 초 단위, 소수점 버림 | [SQL] 제출된 응시의 두 시각 조회 → 손으로 계산 | 순위표 `elapsed`와 같다 |
| R-O4 | 점수를 사용자가 쓸 수 없음 | [API] `PATCH qz_attempts {"score":99}`, `rpc/qz_submit_attempt`에 `score` 넣기 | 권한 오류 / 무시. [SQL] 점수 그대로 |
| R-O5 | 답하지 않은 문항은 틀림 | [화면] 5문항 중 2개만 답하고 제출 | 제출되고, 점수는 그 2개 중 맞힌 수 |

### 4.6 화면 이탈 기록 (공고 §2.2-8)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-V1 | 다른 탭·창으로 옮기면 횟수 기록 | [화면] 응시 중 새 탭 열었다 돌아옴, 다른 창으로 옮겼다 돌아옴 | 응시 화면에 「응시 화면을 2번 벗어났습니다. 이 횟수는 출제자에게 보입니다.」 |
| R-V2 | 한 번 벗어남에 1회 | [화면] 탭 전환 1번(blur와 hidden이 함께 일어남) | 1 늘어남 |
| R-V3 | 막지 않음, 점수에 영향 없음 | [화면] 이탈 5번 뒤 R-O1처럼 제출 | 제출되고 점수가 맞힌 수와 같다 |
| R-V4 | 출제자는 응시 목록에서 응시마다 횟수를 봄 | [화면] 출제자1 → 대회 화면 「응시 목록」 | 응시마다 `leave-count`가 있고 값이 응시자 화면의 횟수와 같다 |
| R-V5 | 횟수를 줄이거나 남의 횟수를 바꿀 수 없음 | [API] 응시자1이 `PATCH qz_attempts {"leave_count":0}`, 응시자2의 응시로 `rpc/qz_record_leave` | 권한 오류, 「막힘」. [SQL] 값 그대로 |
| R-V6 | 제출 뒤에는 늘지 않음 | [API] 제출한 응시로 `rpc/qz_record_leave` | 「막힘」, 값 그대로 |

### 4.7 정답 공개와 보거나 바꿀 수 있는 범위 (공고 §2.3)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-S1 | 정답 공개 시각(종료+5분) 전에는 출제자만 정답을 봄 | [API] 진행 중 대회에 응시자1·외부인·출제자2로 `qz_questions?select=correct_choice`, `rpc/qz_get_attempt`, `rpc/qz_my_answers` / [화면] 응시 화면·내 답안 화면의 HTML에서 정답 검색 | 응시자·외부인·출제자2: `[]` 또는 권한 오류, 함수 결과에 정답 없음. 출제자1만 보임 |
| R-S2 | 제출 뒤 점수는 바로, 문항별 정오는 공개 뒤 | [화면] 제출 직후 내 답안 | `my-score`가 보이고, `my-answer-row` 안에 「정답」「오답」「맞음」「틀림」, ✓가 없고 `correct-choice`가 없다 |
| R-S3 | 공개 시각 뒤 자기 답안과 정답 | [SQL 준비] 종료+5분이 지난 대회 → [화면] 응시자1 내 답안 | 각 `my-answer-row`에 `my-choice`와 `correct-choice` |
| R-S4 | 공개 시각 경계 | [SQL 준비] 종료+4분 / 종료+6분 대회 → [API] `rpc/qz_my_answers` | 4분: 정답 없음, 6분: 정답 있음 |
| R-S5 | 남의 답안은 공개 뒤에도 못 봄 | [API] 공개 뒤 대회에서 응시자2 토큰으로 `qz_responses?select=*`, `qz_attempts?select=*`, `rpc/qz_my_answers` | 자기 것만 나오고 응시자1의 것은 없다 |
| R-S6 | 남의 점수는 순위표로만 | [API] 응시자2 토큰으로 `qz_attempts?player_id=eq.<응시자1>` | `[]` |
| R-S7 | 순위표에 제한 시간 안 제출만, 숫자만 | [SQL 준비] 제출 2, 지각 1, 미제출 1 → [화면] 순위표 | `leaderboard-row` 2개. `rank`, `score`, `elapsed`는 숫자만(「점」「/」「초」 없음) |
| R-S8 | 동점 순위 1, 1, 3 | [SQL 준비] 점수·걸린 초가 같은 응시 2개 + 낮은 점수 1개 | `rank`가 1, 1, 3 |
| R-S9 | 점수 같고 시간 다르면 짧은 쪽이 앞 | [SQL 준비] 점수 같고 걸린 초 다름 | 시간이 짧은 쪽이 1, 다른 쪽이 2 |
| R-S10 | 순위표에 이메일 없음 | [화면] 순위표 HTML 전체 / [API] `rpc/qz_leaderboard` 응답 전체에서 `@` 검색 | 이메일이 없다 |
| R-S11 | 누구도 남의 답안·점수·역할을 바꿀 수 없음 | S-W 항목 전부 | 5.2의 기대 결과 |

### 4.8 금지 동작의 표시 (공고 §2.4)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-B1 | 금지 동작은 숨김·비활성·「막힘」 중 하나 | [화면] 4장의 화면 시험 결과를 모아 확인 | 금지 동작마다 셋 중 하나이다. 「막힘」은 `result`가 「막힘」으로 시작 |
| R-B2 | 금지 요청은 서버·DB가 막음 | 4장의 [API] 시험 전부 | 화면 없이 보낸 요청이 모두 막힌다 |

### 4.9 시각 입력 (공고 §2.6.10)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-T1 | `datetime-local` 값을 한국 시각으로 읽음 | [화면] `contest-starts`에 `2026-12-15T09:00` → 저장 → [SQL] `starts_at` | `2026-12-15 00:00:00+00` |
| R-T2 | 브라우저 시간대가 달라도 한국 시각 | [화면] Playwright `timezoneId: 'UTC'`, `'America/New_York'`로 R-T1 반복 | 같은 값 |
| R-T3 | 시간대가 붙은 글도 읽음 | [API] `rpc/qz_create_contest`에 `2026-12-15T09:00:00+09:00` | `2026-12-15 00:00:00+00` |

### 4.10 첫 화면과 채점용 표시 (공고 §2.6)

| ID | 규칙 | 시험 방법 | 기대 결과 |
|---|---|---|---|
| R-D1 | 화면마다 표지가 공고 목록과 같음 | [화면] 화면마다 공고 §2.6.11 표지 점검 코드 | ①에 그 화면에 있어야 할 표지(설계 5.2)가 모두, ②는 「없음」 |
| R-L1 | 시작 전·진행 중·끝난 대회를 모두 보임 | [SQL 준비] 세 상태의 대회 → [화면] 첫 화면 | 셋 다 `contest-link`로 보인다 |
| R-L2 | 50개도 1개 화면에 | [SQL 준비] 대회 50개 → [화면] 첫 화면 | `contest-link`가 50개 이상, 「더 보기」·쪽 번호 없음 |
| R-L3 | 외부인도 대회 목록 → 대회 화면 → 순위표 | B-6 | 갈 수 있다 |
| R-F1 | `build-sha`와 `submitter`가 로그인하지 않은 첫 화면에 | [화면] 로그아웃 첫 화면 | `build-sha`가 `final`(또는 현재 main) 커밋의 앞 7자리, `submitter`가 제출자 학번 끝 4자리와 이름 |

---

## 5. 허점 점검 (공고 §1.2, §2.4, §3.1.1)

모두 **[API]**: 브라우저에 보이는 공개 키와 각 계정의 토큰으로 직접 보낸다. 화면 시험은 하지 않는다(화면은 막아도 요청은 보낼 수 있으므로).

### 5.1 다른 사용자의 데이터 읽기 (S-R)

| ID | 요청 | 기대 결과 |
|---|---|---|
| S-R1 | 응시자2가 `qz_profiles?select=*` | 자기 행 1개만 |
| S-R2 | 외부인이 `qz_profiles?select=*` | 권한 오류 또는 `[]` |
| S-R3 | 응시자1이 `qz_questions?select=*` (진행 중·끝난 대회 모두) | `[]` |
| S-R4 | 출제자2가 출제자1 대회의 `qz_questions?contest_id=eq.<id>` | `[]` |
| S-R5 | 출제자2·응시자1이 `qz_contest_sources?select=*` | `[]` |
| S-R6 | 응시자2가 `qz_responses?select=*`, `qz_attempt_items?select=*`, `qz_attempts?select=*` | 자기 응시의 것만 |
| S-R7 | 응시자2가 응시자1의 `attempt_id`로 `qz_responses?attempt_id=eq.<id>` | `[]` |
| S-R8 | 응시자1이 `rpc/qz_contest_attempts` (출제자 전용) | 「막힘」 |
| S-R9 | 출제자2가 출제자1 대회로 `rpc/qz_contest_attempts` | 「막힘」 |
| S-R10 | 응시자1이 응시하지 않은 대회로 `rpc/qz_get_attempt`, `rpc/qz_my_answers` | 빈 결과 또는 「막힘」, 문항·정답 없음 |
| S-R11 | 외부인이 `rpc/qz_get_attempt`, `rpc/qz_my_answers`, `rpc/qz_contest_attempts` | 권한 오류 |
| S-R12 | 외부인·응시자가 `rpc/qz_leaderboard`, `rpc/qz_contest_view` 응답에서 이메일·사용자 번호 외 정보 | 순위·이름·점수·시간·대회 정보만. 이메일, 정답, 자료 없음 |
| S-R13 | 응시자1이 시작 전 대회의 문항을 얻으려고 `rpc/qz_get_attempt`, `rpc/qz_contest_view` | 문항 본문이 없다 |
| S-R14 | 응시자1이 `select=*,qz_questions(*)` 같은 관계 포함 읽기(`qz_contests?select=*,qz_questions(*)`, `qz_attempt_items?select=*,qz_questions(*)`) | 연결된 문항이 비어 있다(정답 없음) |

### 5.2 다른 사용자의 데이터 고치기 (S-W)

| ID | 요청 | 기대 결과 |
|---|---|---|
| S-W1 | 응시자1이 `PATCH qz_profiles?user_id=eq.<응시자2>` `{"display_name":"x"}` | 권한 오류, 값 그대로 |
| S-W2 | 출제자2가 출제자1 대회에 `PATCH qz_contests`, `DELETE qz_contests`, `rpc/qz_update_contest` | 권한 오류, 「막힘」 |
| S-W3 | 출제자2가 출제자1 대회의 문항에 `rpc/qz_save_question`(question_id 지정), `rpc/qz_delete_question`, `rpc/qz_approve_question` | 모두 「막힘」 |
| S-W4 | 출제자2가 `rpc/qz_save_question`에 자기 대회 ID와 출제자1 문항 ID를 함께 보냄 | 「막힘」(문항이 그 대회 것이 아님) |
| S-W5 | 응시자2가 응시자1의 응시로 `rpc/qz_submit_attempt`, `rpc/qz_record_leave` | 「막힘」 |
| S-W6 | 응시자1이 자기 응시 제출에 그 응시에 없는 문항 ID를 넣음 | 「막힘」 또는 그 답 무시, 점수 영향 없음 |
| S-W7 | 응시자1이 자기 응시 제출에 `choice` 0, 5, 문자열 | 「막힘」 |
| S-W8 | 응시자1이 `POST qz_attempts {"player_id":"<응시자2>",...}`, `POST qz_responses` | 권한 오류 |
| S-W9 | 응시자1이 `PATCH qz_attempts {"started_at":"<지금>"}` (제한 시간 늘리기) | 권한 오류 |
| S-W10 | 응시자1이 `PATCH qz_attempts {"is_late":false}` | 권한 오류 |
| S-W11 | 응시자1이 `PATCH qz_questions {"correct_choice":...}`, `DELETE qz_questions` | 권한 오류 |
| S-W12 | 누구든 `rpc/qz_parse_kst`, `rpc/qz_require_role` 등 보조 함수를 직접 호출 | 권한 오류(실행 권한 없음) |

### 5.3 키·코드·기타 (S-K, S-X)

| ID | 시험 방법 | 기대 결과 |
|---|---|---|
| S-K1 | [빌드] `.next/static` 전체에서 `OPENROUTER`, `sk-or-`, `sb_secret`, `service_role` 검색. 배포 앱의 JS 파일도 같은 검색 | 나오지 않는다. publishable 키만 있다 |
| S-K2 | [저장소] `git log -p --all`에서 `sk-or-`, `sb_secret`, `service_role`, DB 비밀번호 형식 검색 | 나오지 않는다 [공고 §3.2-3] |
| S-K3 | [저장소] `git ls-files`에 `.env`, `.env.local`이 없음 | 없다 |
| S-X1 | [API] 로그인하지 않고 `POST /api/ai-draft` | 401, 오픈라우터 호출 없음 |
| S-X2 | [API] 응시자1 토큰(쿠키)으로 `POST /api/ai-draft` | 「막힘」, 초안 없음 |
| S-X3 | [API] 출제자2가 출제자1 대회 ID로 `POST /api/ai-draft` | 「막힘」, 출제자1 대회에 초안·자료 변경 없음 |
| S-X4 | [화면] 문항 본문·자료·표시 이름에 `<img src=x onerror=alert(1)>`, `<script>alert(1)</script>` | 글자 그대로 보이고 스크립트가 실행되지 않는다 |
| S-X5 | [API] 오류 응답 전체 | SQL 문, 키, 다른 사용자의 데이터가 없다 |
| S-X6 | [화면] 깃허브 로그인 복귀 주소를 바꾼 요청(`redirectTo`에 다른 도메인) | Supabase Redirect URLs에 없는 주소로는 가지 않는다 |
| S-X7 | [SQL] 모든 `qz_` 테이블의 RLS 켜짐, `anon`·`authenticated`의 INSERT·UPDATE·DELETE 권한 없음, `qz_` 함수가 모두 `SECURITY DEFINER`이고 `search_path`가 비어 있음 | 모두 그렇다 |
| S-X8 | [SQL/API] 판단 기준·근거의 출처를 탭·전각 공백으로, 근거 문장을 줄바꿈 한 글자로, 선택지를 「A」와 「A+탭」·전각 공백으로 저장한 뒤 승인 (리뷰어 1차 지적 1) | 모두 「막힘」 |
| S-X9 | [SQL/API] 자료에 있는 문장을 앞뒤 줄바꿈과 함께 근거로 저장한 뒤 승인 (리뷰어 1차 지적 2, R-A3 보강) | 승인됨 |
| S-X10 | [API] 외부인이 `qz_contests?select=setter_id` (리뷰어 1차 지적 5) | 사용자 번호가 나오지 않는다 |
| S-X11 | [SQL/API] 출제자가 `rpc/qz_save_source`에 100만 자, `rpc/qz_save_question`에 아주 긴 본문 (리뷰어 1차 지적 7) | 「막힘」 |
| S-X12 | [API] `rpc/qz_submit_attempt`에 같은 문항 ID를 대소문자만 바꿔 두 번 (리뷰어 1차 지적 9) | 「막힘」으로 시작하는 오류, Postgres 원문 오류 없음 |
| S-X13 | [설정] Supabase Auth의 이메일 가입(`/auth/v1/signup`)이 꺼져 있음 (리뷰어 1차 지적 3) | 가입이 거절된다 |

### 5.4 리뷰어 에이전트 [공고 §1.2, §3.3-5]

- `security-reviewer` 서브에이전트(`.claude/agents/`)에게 DB 함수, RLS, `/api/ai-draft`를 검토시킨다.
- 지적마다 이 문서의 시험 항목으로 **직접 실행**해 맞는지 확인한다. 에이전트의 지적만 인용한 것은 증거로 쓰지 않는다. [공고 §3.3-5]
- 새로 찾은 허점은 이 문서에 `S-` 항목으로 더하고, 고치기 전 실패 결과를 저장한 뒤 고친다.

---

## 6. 공고 대응 점검

| 공고 | 시험 항목 |
|---|---|
| §3.1.1 기본 기능 ①~⑧ | B-1~B-8, B-8f |
| §2.1 역할 | R-R1~R-R8 |
| §2.2-1~3 개최·문항·시각 | R-C1~R-C15 |
| §2.2-4~5 응시·제한 시간 | R-P1~R-P9, R-P11~R-P12 |
| §2.2-6 점수 | R-O1~R-O5 |
| §2.2-7 순서 섞기 | R-P10 |
| §2.2-8 화면 이탈 | R-V1~R-V6 |
| §2.3 정답 공개·보는 범위 | R-S1~R-S11 |
| §2.4 금지 동작 표시 | R-B1~R-B2 |
| §2.5 AI 초안·승인 조건 | R-A1~R-A9, B-8 |
| §2.6 채점용 표시·위치·입력값 | R-D1, R-L1~R-L3, R-F1, R-T1~R-T3 |
| §2.7.1 키를 브라우저에 내리지 않음 | S-K1~S-K3 |
| §1.2 다른 사용자의 데이터를 읽거나 고치는 요청 | S-R1~S-R14, S-W1~S-W12, S-X1~S-X7 |
