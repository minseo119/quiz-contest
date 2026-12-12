"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";
import { startLeaveTracker } from "@/lib/leave-tracker";
import { leaveMessage, submitMessage, type AttemptData, type AttemptStatus } from "@/lib/attempt";
import ResultMessage from "./ResultMessage";

const LIMIT_SECONDS = 300;

type Answers = Record<string, number>;

function storageKey(attemptId: string) {
  return `qz-attempt-${attemptId}`;
}

function loadAnswers(attemptId: string): Answers {
  try {
    const raw = window.localStorage.getItem(storageKey(attemptId));
    const data = raw ? (JSON.parse(raw) as unknown) : {};
    return data && typeof data === "object" ? (data as Answers) : {};
  } catch {
    return {};
  }
}

// 응시 화면. 그 응시의 문항 전체를 1개 화면에 보이는 순서대로 보인다. [공고 §2.6.6, 설계 5.4]
// - attempt-question 안에 그 문항의 answer-choice 4개를 둔다.
// - 고른 답은 localStorage(키: 응시 ID)에 두어 새로고침 뒤 복원하고, 제출 때 한꺼번에 보낸다.
// - 제한 시간이 지나도 문항·선택지·submit-answers를 그대로 둔다(지각 제출). 판정은 DB가 한다.
export default function AttemptView({ contestId, initial }: { contestId: string; initial: AttemptData }) {
  const attemptId = initial.attempt_id;
  const [status, setStatus] = useState<AttemptStatus>(initial.status);
  const [answers, setAnswers] = useState<Answers>({});
  const [leaveCount, setLeaveCount] = useState(initial.leave_count);
  const [result, setResult] = useState(
    initial.status === "in_progress" ? "" : submitMessage(initial.status, initial.score),
  );
  const [busy, setBusy] = useState(false);

  const deadlineMs = new Date(initial.deadline).getTime();
  // 화면의 「지금」(서버 시각 기준). 첫 렌더는 서버가 준 시각으로 그려 서버·브라우저의 글이 같게 한다.
  const [now, setNow] = useState(() => new Date(initial.server_now).getTime());

  const inProgress = status === "in_progress";

  useEffect(() => {
    if (!inProgress) return;
    // 서버 시각과 브라우저 시각의 차이를 처음 받을 때 계산해 보정한다(표시용, 판정은 DB). [설계 5.4]
    const offsetMs = new Date(initial.server_now).getTime() - Date.now();
    // 새로고침 전에 고른 답을 복원한다.
    // eslint-disable-next-line react-hooks/set-state-in-effect -- localStorage는 브라우저에서만 읽을 수 있다
    setAnswers(loadAnswers(attemptId));
    const timer = window.setInterval(() => setNow(Date.now() + offsetMs), 1000);
    const stop = startLeaveTracker(async () => {
      const res = await callRpc<number>(createClient(), "qz_record_leave", { p_attempt_id: attemptId });
      if (res.ok) setLeaveCount(res.data);
    });
    return () => {
      window.clearInterval(timer);
      stop();
    };
  }, [attemptId, inProgress, initial.server_now]);

  function choose(questionId: string, no: number) {
    setAnswers((prev) => {
      const next = { ...prev, [questionId]: no };
      try {
        window.localStorage.setItem(storageKey(attemptId), JSON.stringify(next));
      } catch {
        // 저장 공간을 못 쓰면 복원만 못 할 뿐 제출에는 지장이 없다.
      }
      return next;
    });
  }

  async function onSubmit() {
    setBusy(true);
    const res = await callRpc<{ status: AttemptStatus; score: number }>(createClient(), "qz_submit_attempt", {
      p_attempt_id: attemptId,
      p_answers: answers,
    });
    setBusy(false);
    if (!res.ok) {
      setResult(res.message);
      return;
    }
    setStatus(res.data.status);
    setResult(submitMessage(res.data.status, res.data.score));
    try {
      window.localStorage.removeItem(storageKey(attemptId));
    } catch {
      // 무시
    }
  }

  const remaining = Math.max(0, Math.ceil((deadlineMs - now) / 1000));
  const overdue = deadlineMs - now <= 0;
  const answered = initial.questions.filter((q) => answers[q.question_id]).length;

  return (
    <div className="attempt">
      {inProgress && (
        <div className="attempt-bar">
          <span className={overdue ? "message" : undefined}>
            {overdue
              ? "제한 시간(5분)이 지났습니다. 지금 내면 지각 제출로 0점 처리됩니다."
              : `남은 시간 ${Math.floor(remaining / 60)}분 ${String(remaining % 60).padStart(2, "0")}초 (제한 ${LIMIT_SECONDS / 60}분)`}
          </span>
          <span>
            {answered}/{initial.questions.length}문항 답함
          </span>
          <span className="muted">{leaveMessage(leaveCount)}</span>
        </div>
      )}

      {inProgress && (
        <ol className="attempt-list">
          {initial.questions.map((q) => (
            <li key={q.question_id} data-testid="attempt-question" className="attempt-question">
              <p className="question-text">
                {q.position}. {q.body}
              </p>
              <div className="attempt-choices">
                {q.choices.map((c, i) => (
                  <label key={c.no} data-testid="answer-choice" className="answer-choice">
                    <input
                      type="radio"
                      name={`q-${q.question_id}`}
                      value={c.no}
                      checked={answers[q.question_id] === c.no}
                      onChange={() => choose(q.question_id, c.no)}
                    />
                    <span>
                      {i + 1}) {c.text}
                    </span>
                  </label>
                ))}
              </div>
            </li>
          ))}
        </ol>
      )}

      {inProgress && (
        <div>
          <button data-testid="submit-answers" type="button" onClick={onSubmit} disabled={busy}>
            답안 제출
          </button>
        </div>
      )}

      <ResultMessage message={result} />

      {!inProgress && (
        <p className="link-row">
          <Link href={`/contests/${contestId}/my`}>내 답안 보기</Link>
          <Link href={`/contests/${contestId}`}>대회 화면으로</Link>
        </p>
      )}
    </div>
  );
}
