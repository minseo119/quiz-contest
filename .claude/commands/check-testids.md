---
description: 화면별 data-testid를 설계 5.2절과 대조한다(코드 검사, 서버 주소를 주면 공고 2.6.11항 점검 코드도 실행)
argument-hint: "[경로(예: /, /login, /contests/[id]) 또는 all] [점검할 서버 주소(선택, 예: http://localhost:3000)]"
allowed-tools: Read, Grep, Glob, Bash(node:*), Bash(curl:*), Bash(git log:*)
---

# 화면별 data-testid 점검 [공고 §2.6, §3.2-7]

인자: `$ARGUMENTS`

- 첫 인자: 점검할 경로. 없거나 `all`이면 설계 5.2절의 모든 경로.
- 둘째 인자(선택): 실행 중인 앱 주소. 있으면 3단계를 한다.

이 명령은 **보고만 한다. 파일을 고치지 않는다.**

## 기준

1. 공고 2.6절의 표지 45개(공고 §2.6.11 점검 코드의 `ALL` 목록과 같음):
   `login-email`, `login-password`, `login-submit`, `login-github`, `logout`, `contest-title`, `contest-starts`, `contest-ends`, `contest-save`, `contest-new`, `question-body`, `question-choice-1`, `question-choice-2`, `question-choice-3`, `question-choice-4`, `question-correct`, `question-save`, `source-text`, `source-save`, `ai-draft`, `question-criterion`, `question-evidence`, `question-evidence-source`, `question-approve`, `contest-link`, `start-attempt`, `attempt-question`, `answer-choice`, `leave-count`, `submit-answers`, `result`, `my-answers`, `my-score`, `my-answer-row`, `my-choice`, `correct-choice`, `my-answers-link`, `leaderboard-row`, `rank`, `name`, `score`, `elapsed`, `leaderboard-link`, `build-sha`, `submitter`
2. 경로별로 있어야 할 표지: `docs/DESIGN.md` 5.2절의 표를 **그때그때 읽어서** 쓴다(이 파일에 옮겨 적지 않는다).

## 1단계: 코드에서 표지 모으기

- `app/`, `components/`의 `.tsx` 파일에서 `data-testid="..."`, `data-testid={'...'}`, `data-testid={`...`}` 값을 Grep으로 모은다.
- 템플릿 글(`question-choice-${n}`)처럼 값이 계산되는 곳은 「계산됨」으로 따로 적고, 만들어질 수 있는 값을 적는다.
- 공통 머리·아래(`app/layout.tsx`, `components/Header.tsx`, `components/Footer.tsx`)의 표지는 모든 경로에 있는 것으로 센다.
- 경로별 파일은 설계 1.4절의 폴더 구성으로 찾고, 그 파일이 불러오는 `components/` 파일까지 따라간다.

## 2단계: 대조

경로마다 아래 표를 만든다.

| 경로 | 파일 | 있어야 할 표지(설계 5.2) | 코드에 있음 | 빠짐 | 공고에 없는 이름 |
|---|---|---|---|---|---|

- 「빠짐」: 설계 5.2절에는 있는데 코드에 없는 표지. 그 화면 파일이 아직 없으면 「화면 없음(PLAN의 해당 태스크 전)」으로 적는다.
- 「공고에 없는 이름」: 코드에 있는데 기준 1의 45개에 없는 이름(오타 의심).
- 설계 5.2절의 주의 사항도 코드로 확인할 수 있는 만큼 본다.
  - `question-approve`가 초안 카드에만 있고, 같은 카드 안에 본문이 **글자로** 있는가 [공고 §2.6.10]
  - `answer-choice`가 `attempt-question` **안에** 있는가
  - `my-answer-row` 안에 정답 공개 전 「정답」「오답」「맞음」「틀림」, ✓ 글이 없는가 [공고 §2.6.7]
  - `build-sha`, `submitter`가 로그인과 상관없이 보이는가 [공고 §2.6.9]

## 3단계: 실행 중인 앱 점검(서버 주소를 준 경우만)

- 공고 §2.6.11의 점검 코드를 `docs/기말_과제_공고_261204.pdf`에서 **고치지 않고** 그대로 가져와, Playwright(`require('playwright')`)로 그 경로를 연 뒤 `page.evaluate`로 실행한다.
- 콘솔에 찍힌 ①, ② 줄을 **원문 그대로** 보인다. 실행하기 전 `git log -1 --oneline`도 함께 보인다. [공고 §3.3-5 나]
- 로그인이 필요한 화면은 로그인하지 않은 상태로 본 결과임을 적는다.
- 스크립트는 저장소 밖(임시 폴더)에 만든다.

## 보고

- 위 표, 3단계 출력 원문(했으면), 「빠짐」과 「공고에 없는 이름」의 목록을 보인다.
- 실제로 실행하지 않은 단계는 「하지 않음」이라고 적는다. 코드만 읽은 결과를 「화면에서 확인했다」고 쓰지 않는다. [CLAUDE.md 규칙 6]
