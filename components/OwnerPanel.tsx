"use client";

import { useState } from "react";
import ResultMessage from "./ResultMessage";
import ContestEditor from "./ContestEditor";
import SourceEditor from "./SourceEditor";
import QuestionForm from "./QuestionForm";
import QuestionCard from "./QuestionCard";
import AiDraftButton from "./AiDraftButton";
import type { Question } from "@/lib/question";

// 대회 화면 가운데 그 대회의 출제자에게만 보이는 부분: 대회 고치기, 자료, 문항 넣기, 문항 카드.
// result는 이 화면에 1개만 두고, 모든 동작의 「막힘」 글을 여기에 보인다. [설계 5.2, 5.3]
export default function OwnerPanel({
  contestId,
  title,
  startsAt,
  endsAt,
  sourceText,
  questions,
}: {
  contestId: string;
  title: string;
  startsAt: string;
  endsAt: string;
  sourceText: string;
  questions: Question[];
}) {
  const [result, setResult] = useState("");
  const [notice, setNotice] = useState("");
  const [editing, setEditing] = useState<Question | null>(null);
  // 자료 칸의 글은 AI 초안 단추도 쓰므로 여기서 갖는다.
  const [source, setSource] = useState(sourceText);

  function onResult(message: string, okNotice = "") {
    setResult(message);
    setNotice(message ? "" : okNotice);
  }

  return (
    <div className="owner-panel">
      <ContestEditor
        contestId={contestId}
        title={title}
        startsAt={startsAt}
        endsAt={endsAt}
        onResult={onResult}
      />

      <SourceEditor contestId={contestId} text={source} setText={setSource} onResult={onResult} />

      <AiDraftButton contestId={contestId} sourceText={source} onResult={onResult} />

      <QuestionForm
        key={editing?.id ?? "new"}
        contestId={contestId}
        editing={editing}
        onDone={() => setEditing(null)}
        onResult={onResult}
      />

      <ResultMessage message={result} />
      {notice && <p className="notice">{notice}</p>}

      <section className="form-stack">
        <h2>문항 ({questions.length}개, 승인 {questions.filter((q) => q.approved).length}개)</h2>
        {questions.length === 0 ? (
          <p className="muted">아직 문항이 없습니다.</p>
        ) : (
          questions.map((q, i) => (
            <QuestionCard
              key={q.id}
              question={q}
              index={i + 1}
              onEdit={(question) => {
                setEditing(question);
                window.scrollTo({ top: 0, behavior: "smooth" });
              }}
              onResult={onResult}
            />
          ))
        )}
      </section>
    </div>
  );
}
