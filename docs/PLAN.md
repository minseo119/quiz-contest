# 구현 계획

## 0. 문서 정보

- 기준 문서: `docs/기말_과제_공고_261204.pdf`(공고), `docs/PRD.md`(PRD), `docs/DESIGN.md`(설계)
- 이 문서는 설계를 구현할 순서와 태스크를 정한다. 무엇을 만들지는 PRD와 설계를 따른다.
- 시험 항목은 `docs/TEST-PLAN.md`에 있다. 이 문서의 「확인 방법」에 나오는 `B-`, `R-`, `S-` 번호는 시험 계획의 항목 번호이다.

### 0.1 일정

| 날짜 | 할 일 |
|---|---|
| 12/11(금) | T0~T3 |
| 12/12(토) | T4~T8 |
| 12/13(일) | T9~T12 |
| 12/14(월) | T13~T16, **23:59 마감** [공고 §1.1] |
| 12/15(화) 08:00까지 | 저장소 공개 전환 [공고 §4.1-1] |
| 12/15~12/16 | 채점 기간. 아무것도 바꾸지 않음, DB 일시정지 확인 [공고 §1.1] |

### 0.2 모든 태스크에 공통인 규칙

- 태스크 하나를 마칠 때마다 커밋하고 main에 푸시한다. Vercel이 main을 Production으로 배포한다.
- 「확인 방법」은 **실제로 실행해서 결과를 본 뒤에만** 끝났다고 적는다. [CLAUDE.md 규칙 6]
- 클로드의 결과에서 틀린 곳을 찾으면 고치기 전에 그 상태를 먼저 커밋하고, 대화 화면을 캡처하고, 실제와 다름이 드러난 출력을 `report/evidence/`에 저장한 뒤 고친다. [공고 §1.2, §3.3-5]
- 비밀 값(오픈라우터 키, DB 비밀번호, 채점용 계정 비밀번호)은 코드, 커밋, 문서에 넣지 않는다. [CLAUDE.md 규칙 4]
- 공고 §3.2-9의 「같은 파일」에 해당하지 않도록, 강의 노트나 다른 저장소의 파일을 그대로 복사해 오지 않는다.

---

## 1. 태스크 목록과 순서

```mermaid
flowchart TD
  T0[T0 외부 서비스 준비] --> T1[T1 Next.js 뼈대와 공통 화면]
  T1 --> T2[T2 클로드 설정 파일]
  T1 --> T3[T3 첫 배포]
  T0 --> T4[T4 DB 테이블·제약·RLS]
  T4 --> T5[T5 DB 함수]
  T3 --> T6[T6 로그인·역할 선택]
  T5 --> T6
  T6 --> T7[T7 채점용 계정]
  T6 --> T8[T8 첫 화면·대회 개최]
  T8 --> T9[T9 대회 화면: 자료·문항·승인]
  T9 --> T10[T10 AI 초안]
  T9 --> T11[T11 응시·화면 이탈·제출]
  T11 --> T12[T12 내 답안·순위표·응시 목록]
  T10 --> T13[T13 허점 점검·리뷰어 에이전트]
  T12 --> T13
  T7 --> T13
  T13 --> T14[T14 배포 앱 화면 시험]
  T14 --> T15[T15 README·schema.sql·보고서]
  T15 --> T16[T16 마감 판과 제출물]
```

| 순서 | 태스크 | 앞선 태스크 |
|---|---|---|
| 1 | T0 외부 서비스 준비 | |
| 2 | T1 Next.js 뼈대와 공통 화면 | T0 |
| 3 | T2 클로드 설정 파일 | T1 |
| 4 | T3 첫 배포 | T1 |
| 5 | T4 DB 테이블·제약·RLS | T0 |
| 6 | T5 DB 함수 | T4 |
| 7 | T6 로그인·역할 선택 | T3, T5 |
| 8 | T7 채점용 계정 | T6 |
| 9 | T8 첫 화면·대회 개최 | T6 |
| 10 | T9 대회 화면: 자료·문항·승인 | T8 |
| 11 | T10 AI 초안 | T9 |
| 12 | T11 응시·화면 이탈·제출 | T9 |
| 13 | T12 내 답안·순위표·응시 목록 | T11 |
| 14 | T13 허점 점검·리뷰어 에이전트 | T7, T10, T12 |
| 15 | T14 배포 앱 화면 시험 | T13 |
| 16 | T15 README·schema.sql·보고서 | T14 |
| 17 | T16 마감 판과 제출물 | T15 |

---

## 2. 태스크

### T0 외부 서비스 준비 (학생이 직접)

비밀 값을 다루므로 학생이 각 서비스 화면에서 직접 한다. 클로드는 값을 받지 않는다.

| 할 일 | 근거 |
|---|---|
| Supabase 프로젝트 준비(강의 6장·8장 프로젝트 재사용 가능), 프로젝트 주소와 publishable 키 확인 | 공고 §2.7.2, §4.1-3 |
| Supabase Auth: 이메일 가입 확인 끄기 또는 계정을 자동 확인으로 만들기 | 공고 §4.2-1 |
| 깃허브 OAuth App 만들기(콜백: `https://<프로젝트ID>.supabase.co/auth/v1/callback`), Supabase에 GitHub 공급자 등록 | 설계 4.1 |
| 오픈라우터 키 발급 | 설계 7장 |
| Vercel 프로젝트를 이 저장소에 연결(기본 브랜치 `main`) | 공고 §4.1-2 |
| Supabase MCP, Playwright MCP 연결 | 공고 §3.3-4 |

**만들 파일:** 없음
**확인 방법:**
- Supabase MCP로 프로젝트의 테이블 목록을 불러 응답이 오는 것을 본다.
- Playwright MCP로 아무 페이지를 열어 응답이 오는 것을 본다.
- 결과 화면은 공고 §3.3-4의 보고서 증거로 쓸 수 있게 캡처한다.

### T1 Next.js 뼈대와 공통 화면

**만들 파일:**
- `package.json`, `package-lock.json`, `tsconfig.json`, `next.config.ts`, `eslint.config.mjs`
- `.gitignore` (`.env*.local`, `node_modules`, `.next` 포함)
- `.env.example` (변수 **이름만**, 값 없음 — 설계 1.3의 표)
- `app/layout.tsx` (공통 머리, 공통 아래: `build-sha`, `submitter`)
- `app/page.tsx` (빈 대회 목록 자리)
- `components/Footer.tsx`, `components/Header.tsx`
- `lib/time.ts` (한국 시각 표시)

**확인 방법:**
- `npm run build`와 `npm run lint`가 오류 없이 끝난다.
- `npm run dev`로 연 첫 화면에서 공고 §2.6.11 표지 점검 코드를 돌리면 ①에 `build-sha`, `submitter`가 나온다.
- `git status`에 `.env.local`이 나오지 않는다.

### T2 클로드 설정 파일

공고가 저장소에 요구하는 파일이다. 개발에 쓰면서 고친다.

**만들 파일:**
- `.claude/commands/check-testids.md` — 화면별 `data-testid` 점검(설계 5.2와 대조) [공고 §3.2-7]
- `.claude/commands/verify-rule.md` — 규칙 하나를 공개 키 직접 요청으로 시험하고 출력 원문을 남김
- `.claude/agents/security-reviewer.md` — 다른 사용자의 데이터를 읽거나 고치는 요청, 2장 규칙 위반을 찾는 리뷰어 [공고 §1.2, §3.3-3]
- `.claude/agents/rule-checker.md` — 변경된 코드·SQL을 PRD 규칙 번호와 대조
- `.claude/skills/supabase-rls/SKILL.md` — 이 프로젝트의 RLS·DB 함수 작성 규칙(설계 2.1) [공고 §3.3-3]

**확인 방법:**
- `/check-testids`를 한 번 실행해 결과가 나오는 것을 본다.
- 서브에이전트를 한 번 불러 응답을 받는다.
- 보고서에 「서브에이전트와 스킬을 구별해 활용한 원칙」을 적을 수 있게 그 대화의 세션 이름과 시각을 적어 둔다. [공고 §3.3-3]

### T3 첫 배포

**만들 파일:** 없음(Vercel 환경 변수 설정은 학생이 Vercel 화면에서)

**확인 방법:**
- Vercel Production 주소의 첫 화면에서 `build-sha`가 `git log -1 --oneline`의 앞 7자리와 같다.
- `submitter`가 보인다.
- 이 화면을 캡처한다(이후 배포 앱 증거의 기준). [공고 §3.3-5 나]

### T4 DB 테이블·제약·RLS

**만들 파일:**
- `db/migrations/001_tables.sql` — 설계 3.1의 테이블 7개, 열, 제약
- `db/migrations/002_rls.sql` — RLS 켜기, `REVOKE ALL`, 설계 3.3의 GRANT와 SELECT 정책

**확인 방법:**
- Supabase MCP로 SQL을 적용하고, 테이블 목록·열·제약·정책 목록을 불러 설계 3.1, 3.3과 대조한다.
- Supabase MCP로 `anon`·`authenticated`의 테이블 권한을 조회해 INSERT·UPDATE·DELETE가 없음을 본다.
- 이 대화 화면을 캡처한다(공고 §3.3-4 「Supabase MCP로 테이블과 접근 설정을 확인한 대화 화면」).

### T5 DB 함수

**만들 파일:**
- `db/migrations/003_helpers.sql` — `qz_parse_kst`, `qz_require_role`, `qz_require_owner_before_start`, `qz_has_superlative`
- `db/migrations/004_functions.sql` — 설계 3.4.2의 함수 16개, 실행 권한
- `tests/db/functions.sql` — Supabase MCP로 돌리는 함수 단위 시험(TEST-PLAN 4장의 SQL 시험)

**확인 방법:**
- Supabase MCP로 함수 목록과 각 함수의 `SECURITY DEFINER`, `search_path` 설정, 실행 권한을 조회해 설계와 대조한다.
- `qz_parse_kst('2026-12-15T09:00')`이 `2026-12-15 00:00:00+00`을 돌려주는 것을 본다.
- `qz_parse_kst('2026-12-15T09:00:00+09:00')`도 같은 값을 돌려주는 것을 본다.
- `tests/db/functions.sql`의 결과 원문을 저장한다.
- Supabase MCP로 함수 권한을 바꾸는 대화가 있으면 캡처한다(공고 §3.3-4 「클로드에게 시켜 Supabase MCP로 접근 설정을 바꾼 대화 화면」).

### T6 로그인·역할 선택

**만들 파일:**
- `lib/supabase/server.ts`, `lib/supabase/browser.ts`, `middleware.ts`
- `lib/rpc.ts` (DB 함수 호출, 오류 → `result` 글)
- `app/login/page.tsx` (`login-email`, `login-password`, `login-submit`, `login-github`)
- `app/auth/callback/route.ts`
- `app/onboarding/page.tsx` (역할 선택)
- `components/Header.tsx` 수정 (`logout`)

**확인 방법:**
- 배포 앱에서 `login-github` → 깃허브 인증 → **배포 주소로 복귀**(주소창 캡처). [B-7]
- 역할이 없는 깃허브 계정은 `/onboarding`으로 가고, 역할을 고른 뒤 다시 로그인하면 `/onboarding`이 나오지 않는다.
- `logout` 뒤 첫 화면이 비로그인 상태로 보인다.
- 이 과정의 화면을 캡처한다(공고 §3.3-7 「깃허브 로그인을 설정한 과정」「깃허브 계정으로 로그인해 앱을 쓴 화면」).

### T7 채점용 계정

**만들 파일:**
- `db/seed/grader_profiles.sql` — `qz_profiles` 행 5개를 넣는 SQL. 사용자 번호는 Supabase에서 조회해 넣고, **비밀번호는 넣지 않는다**.

**확인 방법:**
- Supabase 대시보드에서 계정 5개(공고 §4.2-1 표의 이메일)를 자동 확인으로 만든다(학생).
- Supabase MCP로 `qz_profiles`를 조회해 표시 이름 5개와 역할(`setter` 2, `player` 3)을 본다.
- 배포 앱 `/login`에서 5개 계정으로 각각 로그인해, `/onboarding`이 나오지 않고 첫 화면으로 가는 것을 본다.

### T8 첫 화면·대회 개최

**만들 파일:**
- `app/page.tsx` (대회 목록 `contest-link`, `contest-new`)
- `app/contests/new/page.tsx` (`contest-title`, `contest-starts`, `contest-ends`, `contest-save`, `result`)
- `components/ResultMessage.tsx`

**확인 방법:**
- 출제자로 `contest-starts`에 `2026-12-15T09:00`을 넣어 저장한 뒤, Supabase MCP로 `starts_at`이 `2026-12-15 00:00:00+00`인지 본다. [R-T1]
- 시작 시각을 과거로 넣으면 `result`가 「막힘」으로 시작한다. [R-C3]
- 길이 5분이면 「막힘」, 6분이면 저장된다. [R-C4]
- 대회 50개를 SQL로 만든 뒤 첫 화면에 50개가 모두 보인다(쪽 나누기 없음). [R-L2]

### T9 대회 화면: 자료·문항·승인

**만들 파일:**
- `app/contests/[id]/page.tsx`
- `components/SourceEditor.tsx` (`source-text`, `source-save`)
- `components/QuestionForm.tsx` (`question-body`, `question-choice-1`~`4`, `question-correct`, `question-criterion`, `question-evidence`, `question-evidence-source`, `question-save`)
- `components/QuestionCard.tsx` (본문 글자, `question-approve`, 수정·삭제)

**확인 방법:**
- 출제자로 자료 저장 → 문항 저장(초안) → 승인이 된다. [B-2]
- 승인 조건 4가지를 하나씩 어긴 초안의 승인이 「막힘」이다. [R-A1~R-A6]
- 승인한 문항 카드에 `question-approve`가 없다.
- 공고 §2.6.11 표지 점검 코드의 ①에 이 화면의 표지가 모두 나온다.

### T10 AI 초안

**만들 파일:**
- `app/api/ai-draft/route.ts`
- `lib/openrouter.ts` (프롬프트, 호출, 시간 제한, 응답 검사)
- `components/AiDraftButton.tsx` (`ai-draft`)

**확인 방법:**
- 무료 모델 2~3개를 실제로 불러 보고 한국어 JSON이 나오는 모델을 `OPENROUTER_MODEL`로 정한다(설계 7.2 【미정】 해소). 호출 출력 원문을 저장한다.
- 배포 앱에서 `ai-draft`를 눌러 초안 카드가 생긴다. [B-8]
- 로컬에서 `OPENROUTER_API_KEY`를 빼고 실행해 `result`가 「실패」로 시작하고, 초점이 `question-body`로 가는 것을 본다. [B-8]
- 빌드된 브라우저 번들(`.next/static`)에서 `OPENROUTER`와 키 앞부분을 검색해 나오지 않는다. [S-K1]

### T11 응시·화면 이탈·제출

**만들 파일:**
- `app/contests/[id]/attempt/page.tsx`
- `components/AttemptView.tsx` (`attempt-question`, `answer-choice`, `submit-answers`, `result`, 남은 시간, 이탈 횟수 안내)
- `lib/leave-tracker.ts` (설계 5.5)
- 대회 화면에 `start-attempt`, 「이어 풀기」 링크

**확인 방법:**
- 응시자로 응시 → 제출 → `result`가 「제출」로 시작한다. [B-3]
- 응시 중 새로고침하면 같은 문항 순서가 나오고 고른 답이 복원된다. [R-P4]
- 다른 탭으로 옮겼다 돌아오면 이탈 횟수가 1 늘어난다(창 전환과 탭 전환 각각). [R-V1]
- 제한 시간 300초 뒤 다시 들어와 제출하면 `result`가 「지각」으로 시작한다. [R-P6]

### T12 내 답안·순위표·응시 목록

**만들 파일:**
- `app/contests/[id]/my/page.tsx` (`my-answers`, `my-score`, `my-answer-row`, `my-choice`, `correct-choice`)
- `app/contests/[id]/leaderboard/page.tsx` (`leaderboard-row`, `rank`, `name`, `score`, `elapsed`)
- `app/contests/[id]/attempts/page.tsx` (`leave-count`)
- 대회 화면에 `my-answers-link`, `leaderboard-link`, 「응시 목록」 링크

**확인 방법:**
- 정답 공개 전 `my-answer-row` 안에 「정답」「오답」「맞음」「틀림」, ✓가 없다. [R-S2]
- 정답 공개 뒤에 `correct-choice`가 보인다. [R-S3]
- 순위표의 `rank`, `score`, `elapsed`가 숫자만이고 동점 처리(1, 1, 3)가 맞다. [R-S7, R-S8]
- 로그아웃 상태로 순위표가 보인다. [B-6]

### T13 허점 점검·리뷰어 에이전트

**만들 파일:**
- `tests/api/` — 공개 키 직접 요청 시험 스크립트(TEST-PLAN 5장 `S-` 항목)
- `tests/api/README.md` — 실행 방법(계정 비밀번호는 실행할 때 환경 변수로 넣음, 파일에 적지 않음)
- 발견한 허점을 고친 `db/migrations/005_*.sql` 등

**확인 방법:**
- `security-reviewer` 서브에이전트에게 DB 함수, RLS, API 경로를 검토시키고, 지적마다 **직접 실행한 결과**로 맞는지 확인한다. [공고 §1.2, §3.3-5]
- `tests/api/`의 모든 `S-` 항목을 실행해 출력 원문과 `git log -1 --oneline`을 함께 저장한다.
- 실패한 항목은 고치기 전 상태를 커밋하고, 고친 뒤 같은 시험을 다시 실행해 결과를 비교한다.

### T14 배포 앱 화면 시험

**만들 파일:**
- `tests/e2e/` — Playwright 시험(TEST-PLAN 3장 `B-` 항목, 화면으로 확인하는 `R-` 항목)

**확인 방법:**
- Playwright MCP로 배포 앱에서 기본 기능 8가지(B-1~B-8)를 차례로 실행하고 화면을 캡처한다(`build-sha`가 보이게). [공고 §3.3-4]
- 화면마다 공고 §2.6.11 표지 점검 코드를 돌려 ②(공고에 없는 이름)가 「없음」인지 본다.

### T15 README·schema.sql·보고서

**만들 파일:**
- `README.md` — 앱 주소, 역할별 쓰는 법(3줄 안팎), 접근 제한 방식(강의 8장 방식), 바꾼 DB 구조(더한 테이블·열) [공고 §4.2-2]
- `db/schema.sql` — Supabase MCP로 현재 테이블·제약·정책·함수를 SQL로 내보냄 [공고 §2.7.2]
- `report/` — 보고서 PDF와 원본(학번은 끝 4자리) [공고 §4.1-5]

**확인 방법:**
- `db/schema.sql`을 빈 스키마에 적용할 수 있는지 Supabase MCP로 시험하거나, 적어도 테이블·정책·함수 목록이 현재 DB와 같은지 대조한다.
- 공고 §3.2-7의 목록(PRD, 설계, 구현 계획, 시험 계획, CLAUDE.md, README.md, 커스텀 명령어)이 모두 저장소에 있는지 `ls`로 본다.
- 저장소 전체에서 비밀 값의 앞부분, `sb_secret`, 실제 사람 이름을 검색해 나오지 않는다. [공고 §3.2-3·4]

### T16 마감 판과 제출물 [공고 §4.1]

**순서:**
1. 모든 작업을 커밋한다(`git status`가 깨끗함).
2. `git tag final`
3. `git push origin main --tags`
4. 저장소 폴더 옆에 `git clone . ../제출용`
5. `제출용` 폴더를 압축해 `학번_저장소.zip`
6. `tar -tf 학번_저장소.zip`에서 `.git/HEAD`가 나오는지 확인
7. 대화 기록 내보내기(세션마다), `학번_대화기록.zip`으로 묶기
8. e-class에 1~3번(저장소 주소, 배포 주소, Supabase 주소와 publishable 키)을 순서대로 1줄씩 적고, 4~6번 파일 첨부

**확인 방법:**
- `git ls-remote origin`에서 `refs/tags/final`이 마감 판 커밋을 가리킨다.
- 배포 앱의 `build-sha`가 `final` 커밋의 앞 7자리와 같다.
- 12/15 08:00 전에 저장소를 공개로 바꾸고, 로그아웃한 브라우저로 저장소 주소를 열어 보인다.
- 12/15 아침에 Supabase 프로젝트가 일시정지되지 않았는지 본다. [공고 §1.1]
- 마감 뒤에는 main, Supabase, Vercel을 바꾸지 않는다. [공고 §3.2-1]
