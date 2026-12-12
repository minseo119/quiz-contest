"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";
import type { Question } from "@/lib/question";

// 문항 카드 1개. 본문은 글자로 보이고, 초안이면 같은 카드 안에 question-approve를 1개 둔다.
// 승인한 문항에는 question-approve를 두지 않고 「승인됨」만 보인다. 승인 취소 단추는 없다. [공고 §2.6.5·2.6.10, PRD F-Q-5·6·9]
// 승인·수정·삭제가 규칙에 막히면 DB 함수의 「막힘」 글을 result에 보인다. [공고 §2.4]
export default function QuestionCard({
  question,
  index,
  onEdit,
  onResult,
}: {
  question: Question;
  index: number;
  onEdit: (q: Question) => void;
  onResult: (message: string, notice?: string) => void;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);

  async function run(fn: string, notice: string) {
    setBusy(true);
    const res = await callRpc(createClient(), fn, { p_question_id: question.id });
    setBusy(false);
    if (!res.ok) {
      onResult(res.message);
      return;
    }
    onResult("", notice);
    router.refresh();
  }

  function onDelete() {
    if (window.confirm("이 문항을 지울까요?")) void run("qz_delete_question", "문항을 지웠습니다.");
  }

  return (
    <article className={`question-card${question.approved ? " approved" : ""}`}>
      <header className="question-card-head">
        <span className="muted">
          {index}번 · {question.origin === "ai" ? "AI 초안" : "손으로 넣음"}
        </span>
        <span className={`status ${question.approved ? "status-running" : ""}`}>
          {question.approved ? "승인됨" : "초안"}
        </span>
      </header>
      <p className="question-text">{question.body}</p>
      <ol className="choice-list">
        {question.choices.map((choice, i) => (
          <li key={i} className={i + 1 === question.correct_choice ? "correct" : undefined}>
            {choice}
            {i + 1 === question.correct_choice && " (정답)"}
          </li>
        ))}
      </ol>
      <dl className="question-meta">
        <dt>판단 기준</dt>
        <dd>{question.criterion || "-"}</dd>
        <dt>근거 문장</dt>
        <dd>{question.evidence || "-"}</dd>
        <dt>근거의 출처</dt>
        <dd>{question.evidence_source || "-"}</dd>
      </dl>
      <div className="button-row">
        {!question.approved && (
          <button
            data-testid="question-approve"
            type="button"
            onClick={() => run("qz_approve_question", "문항을 승인했습니다.")}
            disabled={busy}
          >
            승인
          </button>
        )}
        <button type="button" onClick={() => onEdit(question)} disabled={busy}>
          고치기
        </button>
        <button type="button" onClick={onDelete} disabled={busy}>
          지우기
        </button>
      </div>
    </article>
  );
}
