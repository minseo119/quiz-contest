# 리뷰어 에이전트 1차 검토와 검증 (TEST-PLAN 5.4)

- 시험 때의 판: `b184b3d T12: 내 답안·순위표·응시 목록` (같은 터미널의 `git log -1 --oneline`)
- 시각: 2026-12-13(한국 시각), 클로드 코드 세션(원격)
- 검토: `security-reviewer`, `rule-checker` 서브에이전트가 app/, lib/, components/, proxy.ts, db/schema.sql을 읽고 보고함. 에이전트는 실행하지 않았고 읽기 도구만 씀.
- 검증: 지적마다 Supabase 커넥터(execute_sql)로 프로젝트 jvzyyjuizdtrvuqzogca에서 begin … rollback 트랜잭션으로 직접 실행하거나 코드를 따라감. 시험 뒤 남은 행 없음(남은 대회 6개는 배포 앱에서 만든 「시험 대회 1~6」).
- 에이전트 보고 원문은 같은 폴더의 `review-agents-1.md`.

## security-reviewer 지적의 검증

| # | 지적 | 검증 방법 | 실행 결과 | 판정 |
|---|---|---|---|---|
| 1 | 승인 조건 검사의 `btrim`이 탭·줄바꿈·전각 공백을 공백으로 보지 않음 | 출제자1로 자기 대회(시작 전)에 문항 저장 → `qz_approve_question` | 판단 기준 = 탭 → 승인됨 / 판단 기준 = 전각 공백 → 승인됨 / 근거의 출처 = 탭 → 승인됨 / 근거 문장 = 줄바꿈 한 글자 → 승인됨 / 선택지 「1947미터」와 「1947미터+탭」 → 승인됨 / 선택지 하나 = 전각 공백 → 승인됨 | **사실** (R-APV-1·2·3·4 우회) |
| 2 | 근거 앞뒤에 줄바꿈이 붙으면 자료에 있는 문장도 승인이 막힘(R-A3와 반대) | 자료 줄 중간의 문장을 앞뒤 줄바꿈과 함께 근거로 저장 → 승인 | 「막힘: 근거 문장이 자료에 없음」. 대조: 앞뒤 반각 공백은 승인됨 | **사실** |
| 3 | 이메일 가입이 열려 있으면 보조 계정으로 문항을 미리 보거나 답을 떠볼 수 있음 | Auth 설정은 SQL로 볼 수 없고, 이 컨테이너에서 `/auth/v1/signup`에 닿지 않음 | 실행 못 함 | **확인 못 함** (대시보드 확인 필요) |
| 4 | 시작 시각 경계에서 `now()`(트랜잭션 시작 시각) 때문에 잠금을 기다린 뒤 시작 뒤 변경이 통과할 수 있음 | 코드 확인: `qz_require_owner_before_start`가 `for update`로 잠근 뒤 `now() >= starts_at`을 봄. `now()`는 트랜잭션 시작 시각 | 코드상 그렇게 동작함. 두 세션 동시 실행은 커넥터로 할 수 없어 재현하지 않음 | **코드상 사실, 재현 안 함** (틈은 밀리초) |
| 5 | 외부인이 `qz_contests`를 직접 읽으면 출제자의 `setter_id`가 나옴 | anon 역할로 `select setter_id from qz_contests` | 「1행, setter_id 보임=true」 | **사실** (사용자 번호 노출, 이메일·답안은 아님) |
| 6 | 표시 이름을 사용자가 바꿀 수 있는 `raw_user_meta_data`에서 가져와 「응시자1」 같은 이름을 사칭할 수 있음 | 코드 확인: `qz_set_role`이 `auth.users.raw_user_meta_data`의 full_name → name → user_name을 씀(schema.sql 709~713) | 코드상 그러함. 새 계정으로 실행해 보지는 않음 | **코드상 사실, 재현 안 함** |
| 7 | 자료·문항 길이와 호출 빈도 제한이 없음 | 출제자1로 `qz_save_source`에 100만 자 | 「저장됨」. 20,000자 제한은 /api/ai-draft에만 있음 | **사실** |
| 8 | /api/ai-draft가 Content-Type·Origin을 보지 않음(CSRF는 쿠키 SameSite=Lax에만 기댐) | 코드 확인: route에 검사 없음. `@supabase/ssr` 기본 쿠키 옵션 `sameSite: "lax"` | 코드상 그러함. Lax라 다른 사이트의 POST에는 쿠키가 실리지 않음 | **사실이나 지금은 막힘**(Lax) |
| 9 | 같은 문항 ID를 대소문자만 바꿔 두 번 넣으면 Postgres 원문 오류가 돌아옴 | 응시자1로 응시 → `qz_submit_attempt`에 `{소문자ID:1, 대문자ID:2}` | `duplicate key value violates unique constraint "qz_responses_pkey"` (sqlstate 23505), 응시는 미제출 그대로 | **사실** (규칙 위반은 아니고 오류 글 형식만) |
| 10 | 화면 이탈 횟수는 브라우저가 보고하므로 요청을 막으면 기록 안 됨 | 공고가 「기록만」 요구 | — | 참고(한계) |
| 11 | 선택지의 섞기 전 번호(`no`)를 돌려줌 | PRD 4.2 【결정】 | — | 참고(설계대로) |

## rule-checker 지적의 검증

| # | 지적 | 검증 | 판정 |
|---|---|---|---|
| 1 | R-APV-2·4: `btrim`이 줄바꿈·탭을 지우지 않음 | 위 security-reviewer 1·2와 같은 실행 결과 | **사실** |
| 2 | `formatKst`의 `hour12:false`로 자정이 「24:00」이 될 수 있음 | 이 컨테이너의 Node v22에서 2026-12-14T15:00Z → 「2026. 12. 15. 00:00」, hourCycle h23 | **이 런타임에서는 사실 아님**(Vercel의 Node 판은 확인 안 함) |
| 3 | `SITE_URL` 상수가 실제 Production 주소·Redirect URLs와 같은지 | T6 때 `redirect_to=https://quiz-contest-beta.vercel.app/auth/callback` 확인. 배포 앱에서 복귀는 확인 못 함 | **확인 못 함**(배포 앱에서 B-7) |
| 4 | 배포 앱 `build-sha`가 「local」일 수 있음 | 배포 앱을 열 수 없음 | **확인 못 함** |
| 5 | `my-answer-row` 안에 문항 본문이 있어 본문에 「정답」 같은 낱말이 있으면 걸릴 수 있음 | 코드 확인: MyAnswersView.tsx 35행에 `row.body` | **코드상 사실**(문항 내용에 달림) |

## 그 밖에 이번에 실행한 점검

- S-X7: 모든 `qz_` 테이블 RLS 켜짐, anon·authenticated·public의 SELECT 외 권한 없음, `qz_` 함수 20개 모두 `SECURITY DEFINER`·`search_path=""`. anon 실행 권한은 `qz_contest_view`, `qz_leaderboard`, `qz_list_contests`뿐 → **통과**
- S-K2: `git log -p --all`에서 걸린 4줄은 모두 비밀 값 형식의 이름을 적은 문서·커밋 메시지. 실제 값 없음 → **통과**
- S-K3: `git ls-files`의 env 파일은 `.env.example`뿐 → **통과**
- 배포 앱 시험(외부인 화면): 이 세션에 Playwright MCP가 없어 하지 않음
