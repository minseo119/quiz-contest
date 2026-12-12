# 리뷰어 에이전트 보고 원문 (1차)

판: `b184b3d` 기준. 두 에이전트 모두 읽기 도구(Read, Grep, Glob)만 썼고 실행하지 않았다. 검증 결과는 `S-review-1.md`.

---

## security-reviewer

아래 내용은 모두 코드를 읽고 의심한 것입니다. 아무것도 실행하지 않았으므로 어느 항목도 「확인했다」거나 「막혀 있다」는 뜻이 아닙니다. 공고 §3.3-5에 따라 리뷰어의 지적만으로는 증거가 되지 않으니, 각 항목의 시험을 직접 돌려 봐야 합니다. 파일은 고치지 않았고, `.env` 파일은 열지 않았습니다.

**요약:** 다른 사용자의 데이터를 읽거나 고치는 길은 찾지 못했습니다. 가장 무거운 것은 승인 조건(R-APV) 검사가 탭·줄바꿈·전각 공백을 공백으로 보지 않는 문제(1번)입니다. 같은 원인으로 시험 계획의 R-A3가 실패할 가능성이 큽니다(2번). 이어서 가입 설정에 따라 한 사람이 여러 계정으로 미리 풀어 볼 수 있는 문제(3번)가 있습니다. 나머지는 낮음 또는 참고입니다.

`db/schema.sql`은 DB에서 내보낸 정의라서 실제 DB 상태로 보고 기준으로 삼았습니다. 마이그레이션 002·003은 schema.sql과 같은 내용이었습니다.

| # | 심각도 | 파일:줄 | 무엇이 문제인가 | 어기는 규칙 | 재현·시험 | 확신 정도 | 고칠 방향(제안) |
|---|---|---|---|---|---|---|---|
| 1 | 중간 | `db/schema.sql:294, 300-301, 306, 311-312` (`qz_approve_question`), 같은 판정이 `:680` (`qz_save_source`)에도 있음 | 「비었는지」「앞뒤 공백」 검사에 `btrim(x)`만 씁니다. 인자 없는 `btrim`은 반각 공백(' ')만 지우고 탭·줄바꿈·전각 공백(U+3000)·NBSP는 남깁니다. 그래서 다음이 통과할 수 있습니다. ① 판단 기준 `E'\t'` 또는 `'　'`인 최상급 문항(R-APV-1) ② 근거의 출처 `E'\t'`(R-APV-3) ③ 근거 문장 `E'\n'` 한 글자(자료에 줄바꿈이 있으면 `strpos`가 0보다 커서 R-APV-2 통과). 화면의 근거 칸은 textarea라서 Enter만 쳐도 넣을 수 있습니다. ④ 선택지 `'A'`와 `E'A\t'`가 서로 다른 것으로 판정되고, `'　'` 선택지도 비어 있지 않은 것으로 판정됨(R-APV-4) | 공고 §2.5-3, §2.4 / PRD R-APV-1·2·3·4와 그 【결정】(「비어 있거나 공백뿐이면 막음」) | 시험 계획 R-A1·R-A2·R-A4·R-A5를 공백 대신 탭·줄바꿈·전각 공백으로 다시 돌려 봅니다. API 예: 시작 전 자기 대회에서 `POST /rest/v1/rpc/qz_save_question` `{"p_contest_id":"<id>","p_question_id":null,"p_body":"가장 긴 강은?","p_choices":["A","B","C","D"],"p_correct":1,"p_criterion":"\t","p_evidence":"\n","p_evidence_source":"　","p_origin":"manual"}` → 돌려받은 ID로 `rpc/qz_approve_question`. 기대는 「막힘」. **새 `S-` 항목 제안**(공백이 아닌 빈칸 문자로 승인 조건 우회) | 높음 (`btrim` 기본 동작에 근거) | 앞뒤의 `[[:space:]]`, U+3000, U+00A0를 지우는 보조 함수(예: `qz_trim`, 실행 권한 회수)를 하나 만들어 approve와 save_source 두 곳에서 같이 씁니다 |
| 2 | 중간 (규칙 기능) | `db/schema.sql:300-301` | 1번과 같은 원인입니다. 근거 문장 앞뒤의 줄바꿈이 지워지지 않아 `strpos(자료, E'\n문장\n')`이 됩니다. 문장이 자료의 줄 중간에 있으면 승인이 막힙니다. 시험 계획 R-A3(「앞뒤에 공백·줄바꿈을 붙여 저장 → 승인됨」)와 반대 결과입니다. 복사해 붙일 때 끝에 줄바꿈이 따라오는 경우가 흔합니다. `tests/db/functions.sql`에는 줄바꿈이 붙은 근거로 승인하는 경우가 없어 보입니다 | PRD R-APV-2 【결정】(앞뒤 공백만 없앤 뒤 비교) / TEST-PLAN R-A3 | R-A3를 그대로 돌립니다. SQL 예: 자료 `E'가나다. 라마바.'`, 근거 `E'\n가나다.\n'` → 승인. 기대는 「승인됨」 | 높음 | 1번과 같은 보조 함수로 고칩니다 |
| 3 | 중간 (설정에 따라 다름) | `db/schema.sql:323-345, 523-575` (점수를 바로 공개), `:732-784` (계정마다 1회). 코드 밖의 Supabase Auth 설정 | 응시 1회 제한은 계정 단위입니다. Supabase의 이메일 가입(`/auth/v1/signup`)이 열려 있고 메일 확인이 꺼져 있으면, publishable 키로 계정을 얼마든지 만들 수 있습니다. 이렇게 하면 (가) 보조 계정으로 진행 중인 대회의 문항을 미리 보고 검색할 수 있고, (나) 제출 직후 공개되는 점수로 답을 하나씩 떠볼 수 있습니다. 그런 다음 본 계정으로 응시합니다. 깃허브 계정을 여러 개 쓰는 것도 같은 길입니다. 코드로 알 수 없으므로 설정을 확인해야 합니다 | 공고 §1.2(허점 조작), §2.2-4 / PRD R-ATT-1 | `curl -X POST "$SUPABASE_URL/auth/v1/signup" -H "apikey: <publishable>" -H "Content-Type: application/json" -d '{"email":"probe1@example.com","password":"<임의>","data":{"full_name":"x"}}'` → 응답에 `access_token`이 바로 오는지 봅니다. **새 `S-` 항목 제안** | 낮음~중간 | 대시보드에서 이메일 가입을 끕니다(채점용 계정은 이미 있음). 깃허브 다중 계정은 막을 수 없으므로 보고서에 한계로 적습니다 |
| 4 | 낮음 | `db/schema.sql:226-231` (`qz_require_owner_before_start`), `:746` (`qz_start_attempt`의 `for share`) | 시작 시각 판정에 `now()`(트랜잭션이 시작된 시각)를 씁니다. 다음 순서가 가능해 보입니다. 출제자 요청이 `starts_at` 직전에 시작 → 응시자의 `start_attempt`가 먼저 `for share` 잠금을 잡음 → 출제자의 `for update`가 기다렸다가 진행 → 잠금을 얻은 뒤에도 `now() < starts_at`이라 통과. 그러면 응시가 시작된 뒤 문항 삭제·정답 수정이 들어갈 수 있습니다(삭제는 cascade로 `qz_attempt_items`도 지움). 틈은 수 밀리초입니다 | 공고 §2.2-3 / PRD R-CON-9 | psql 세션 2개로 흉내 냅니다. 세션 A: `begin;`에서 시작 직전 대회 행을 `select … for share`로 잡고 `pg_sleep`. 세션 B: 시작 직전에 `begin;` 뒤 `select qz_delete_question(…)`. A를 commit한 뒤 B의 결과를 봅니다. **새 `S-` 항목 제안**(경계 시각 동시 요청) | 중간 (원리는 맞다고 보지만 실제로 겪을 가능성은 낮음) | 잠금을 얻은 뒤 `clock_timestamp() >= starts_at`으로 다시 검사합니다 |
| 5 | 낮음 | `db/schema.sql:130-131, 149-151` | 외부인(anon)이 `qz_contests`를 직접 읽으면 모든 출제자의 `setter_id`(사용자 번호)가 나옵니다. 앱 코드는 이 테이블을 직접 읽지 않고 `qz_list_contests`·`qz_contest_view`만 씁니다(grep 결과) | PRD 7.2 N-9, 공고 §1.2 마지막 항목 / TEST-PLAN S-R12의 취지 | `curl "$SUPABASE_URL/rest/v1/qz_contests?select=setter_id" -H "apikey: <publishable>"` → uuid 목록이 나오는지 봅니다. **새 `S-` 항목 제안** | 높음 | anon·authenticated의 `qz_contests` SELECT 권한을 회수하거나, `setter_id`를 뺀 열 단위 GRANT로 바꿉니다 |
| 6 | 낮음 | `db/schema.sql:709-721` (`qz_set_role`) | 표시 이름을 사용자가 바꿀 수 있는 `raw_user_meta_data`(가입 때의 `data`, 또는 역할을 고르기 전의 `auth.updateUser`)에서 가져옵니다. 그래서 「응시자1」「출제자1」 같은 이름을 사칭해 순위표·응시 목록을 헷갈리게 할 수 있습니다. XSS는 아닙니다(React가 글자로 표시) | PRD R-ROLE-7 (보조) | 새 계정에서 `supabase.auth.updateUser({data:{full_name:"응시자1"}})` → `rpc/qz_set_role` → 순위표 확인 | 높음 | 이름 중복이나 예약 이름을 막거나, 깃허브는 `user_name`을 우선합니다 |
| 7 | 낮음 | `db/schema.sql:375-404, 606-685`, `app/api/ai-draft/route.ts:15-71` | 길이·개수·호출 빈도 제한이 없습니다. 20,000자 제한은 API 경로에만 있습니다. 누구나 출제자 역할을 고를 수 있으므로 (가) `qz_create_contest`를 대량으로 불러 첫 화면 목록(F-HOME-3, 개수 제한 없음)을 부풀리거나, (나) RPC로 아주 큰 자료·문항을 저장하거나, (다) `/api/ai-draft`를 연달아 불러 오픈라우터 무료 한도를 소진시킬 수 있습니다. (다)가 일어나면 채점 때 `ai-draft`가 「실패」할 수 있습니다 | 일반 보안 수칙(가용성), PRD N-9 | `rpc/qz_save_source`에 1MB짜리 글을 보내 봅니다. `/api/ai-draft`를 반복해 부릅니다. **새 `S-` 항목 제안** | 높음 (제한이 없다는 점) / 영향은 낮음 | DB 함수에 길이 상한을 두고, 사용자당 대회 수·AI 호출 빈도를 제한합니다 |
| 8 | 낮음 | `app/api/ai-draft/route.ts:17-18` | `request.json()`은 Content-Type을 보지 않습니다. 그래서 다른 사이트의 `text/plain` 폼 POST로도 본문이 만들어질 수 있습니다. 이 요청을 막는 것은 Supabase 쿠키의 `SameSite=Lax` 기본값뿐입니다. Origin 검사가 없습니다 | 일반 보안 수칙(CSRF) | 배포 앱의 응답 헤더에서 `sb-…` 쿠키의 SameSite 값을 봅니다. 다른 출처의 HTML 폼(`enctype="text/plain"`)으로 POST해 401이 나오는지 봅니다 | 중간 | `Content-Type: application/json`과 `Origin == SITE_URL`을 확인합니다 |
| 9 | 낮음 | `db/schema.sql:838-840` 등 PostgREST 기본 오류 | 앱 화면은 `toResultMessage`가 「막힘」이 아닌 오류를 감춥니다. 하지만 publishable 키로 직접 요청하면 Postgres 원문 오류가 돌아옵니다. 예: `p_answers`에 같은 uuid를 대소문자만 다르게 두 번 넣으면 `duplicate key … qz_responses_pkey` 오류와 details가 옵니다. 키나 다른 사용자의 데이터는 담기지 않아 보입니다 | PRD N-9(오류 응답) / TEST-PLAN S-X5 | `rpc/qz_submit_attempt`에 `{"<QID소문자>":1,"<QID대문자>":2}`를 보냅니다 | 높음 (규칙 위반은 아님) | 키를 uuid로 바꾼 뒤 중복을 검사하고 「막힘」 글로 바꿉니다 |
| 10 | 참고 | `components/AttemptView.tsx:57-60`, `db/schema.sql:580-600` | 화면 이탈 횟수는 브라우저가 보고하는 값이라, 응시자가 요청을 막으면 기록되지 않습니다. 공고가 「기록만」을 요구하므로 피할 수 없는 한계입니다. 줄이기·남의 기록 바꾸기·제출 뒤 늘리기는 DB가 막도록 짜여 있습니다 | 공고 §2.2-8 | R-V5, R-V6 | — | 보고서에 한계로 적습니다 |
| 11 | 참고 | `db/schema.sql:458` | `qz_get_attempt`가 선택지의 섞기 전 번호(`no`)를 돌려줍니다. 공모자끼리 「원래 2번」처럼 섞인 순서와 상관없이 답을 주고받을 수 있습니다. PRD 4.2 【결정】(섞기 전 번호로 채점)에 따른 설계라 규칙 위반은 아닙니다 | — | — | — | 바꾸지 않아도 됩니다. 응시별로 무작위 토큰을 쓰는 방법은 있습니다 |

참고로, 근거 문장이 자료 속 한 글자(예: 「.」)뿐이어도 R-APV-2를 통과합니다. PRD 【결정】(글자 그대로 들어 있는지만 판정)과 맞으므로 지적이 아니라 참고로만 적습니다.

(이하 「문제가 없다고 본 영역」과 「읽은 파일」 목록은 대화 기록에 있음. 요지: 테이블 권한·RLS, DB 함수 공통 설정, 소유자·ID 확인, 시각·응시 규칙, 역할, /api/ai-draft, 키 노출, 열린 리디렉션, XSS는 코드상 문제를 찾지 못함 — 실행 확인은 아님.)

---

## rule-checker

검토 범위는 받은 경로 전체입니다. 태스크 번호를 받지 않아 PRD 규칙 전체에 대조했습니다. 공고 PDF는 읽지 않았고, PRD 5장과 docs/DESIGN.md 5.2절의 data-testid 표를 기준으로 삼았습니다. 코드는 읽기만 했고 실행하지 않았으므로, 아래 판단은 모두 「코드상」 판단입니다.

전체적으로 규칙을 어긴 곳은 1건(지적 1)이고, 나머지 4건은 위험이 낮은 주의 사항입니다.

1. **R-APV-2, R-APV-4 (TEST-PLAN R-A3, R-A5)** — `db/schema.sql:300-301`, `:311-312`, `:680`. `btrim(text)`는 보통 공백만 지움. `question-evidence`는 textarea이고 값을 trim하지 않고 보냄(`QuestionForm.tsx:55`). 근거 앞뒤 줄바꿈이면 「막힘: 근거 문장이 자료에 없음」. 탭만 다른 선택지, 판단 기준·출처의 「공백뿐」 검사도 같은 문제. 고치는 방향: `btrim(x, E' \t\r\n')` 또는 정규식. 확신 높음.
2. **N-12** — `lib/time.ts:4-12`. `formatKst`가 `hour12: false`를 써서 오래된 런타임에서 자정이 「24:00」일 수 있음(`toKstInput`은 `hourCycle: "h23"`). 확신 낮음.
3. **F-AUTH-1** — `lib/site.ts:3`. 배포 주소 상수가 실제 Production 주소·Redirect URLs와 같은지 코드로 확인 불가. B-7로 직접 확인 권함. 확신 낮음~중간.
4. **F-FOOT-1** — `components/Footer.tsx:7`. 환경 변수가 없으면 「local」. Vercel 설정 확인 사항. 확신 낮음.
5. **F-MY-5** — `components/MyAnswersView.tsx:33-40`. 코드상 공개 전 정답·맞고 틀림 글은 없음. 다만 행 안의 문항 본문에 「정답」 같은 낱말이 있으면 단순 글자 검색에 걸릴 수 있음. 확신 낮음.

(이하 「특히 보라고 한 항목의 결과」, 「맞게 구현된 규칙」, 「읽은 파일」은 대화 기록에 있음. 요지: data-testid 45개 철자 일치, attempt-question 안 answer-choice 4개, 승인 카드에 question-approve 없음, start-attempt 새 응시에만, rank·score·elapsed 숫자만, build-sha·submitter 공통 아래, result 첫 낱말, 한국 시각 입력, 금지 동작 표시가 코드상 맞음.)
