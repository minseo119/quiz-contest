"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";
import type { Question } from "@/lib/question";

// 문항을 손으로 넣는 양식. 저장하면 초안이 된다(수정해도 다시 초안). [공고 §2.6.4·2.6.5, PRD F-Q-2·3·7]
// 승인 조건(최상급 표현의 판단 기준, 자료에 있는 근거 문장, 근거의 출처, 서로 다른 선택지)은
// 승인할 때 DB 함수 qz_approve_question이 검사한다.
export default function QuestionForm({
  contestId,
  editing,
  onDone,
  onResult,
}: {
  contestId: string;
  editing: Question | null;
  onDone: () => void;
  onResult: (message: string, notice?: string) => void;
}) {
  const router = useRouter();
  const [body, setBody] = useState(editing?.body ?? "");
  const [choices, setChoices] = useState<string[]>(editing?.choices ?? ["", "", "", ""]);
  const [correct, setCorrect] = useState(String(editing?.correct_choice ?? 1));
  const [criterion, setCriterion] = useState(editing?.criterion ?? "");
  const [evidence, setEvidence] = useState(editing?.evidence ?? "");
  const [evidenceSource, setEvidenceSource] = useState(editing?.evidence_source ?? "");
  const [busy, setBusy] = useState(false);

  function setChoice(index: number, value: string) {
    setChoices((prev) => prev.map((c, i) => (i === index ? value : c)));
  }

  function reset() {
    setBody("");
    setChoices(["", "", "", ""]);
    setCorrect("1");
    setCriterion("");
    setEvidence("");
    setEvidenceSource("");
  }

  async function onSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    const res = await callRpc<string>(createClient(), "qz_save_question", {
      p_contest_id: contestId,
      p_question_id: editing?.id ?? null,
      p_body: body,
      p_choices: choices,
      p_correct: Number(correct),
      p_criterion: criterion,
      p_evidence: evidence,
      p_evidence_source: evidenceSource,
      p_origin: editing?.origin ?? "manual",
    });
    setBusy(false);
    if (!res.ok) {
      onResult(res.message);
      return;
    }
    onResult("", editing ? "문항을 고쳐 초안으로 저장했습니다." : "문항을 초안으로 저장했습니다.");
    reset();
    onDone();
    router.refresh();
  }

  return (
    <form onSubmit={onSubmit} className="form-stack">
      <h2>{editing ? "문항 고치기" : "문항 넣기"}</h2>
      <label>
        본문
        <textarea data-testid="question-body" rows={3} value={body} onChange={(e) => setBody(e.target.value)} />
      </label>
      {[0, 1, 2, 3].map((i) => (
        <label key={i}>
          선택지 {i + 1}
          <input
            data-testid={`question-choice-${i + 1}`}
            value={choices[i]}
            onChange={(e) => setChoice(i, e.target.value)}
          />
        </label>
      ))}
      <label>
        정답(선택지 번호)
        <select data-testid="question-correct" value={correct} onChange={(e) => setCorrect(e.target.value)}>
          <option value="1">1</option>
          <option value="2">2</option>
          <option value="3">3</option>
          <option value="4">4</option>
        </select>
      </label>
      <label>
        판단 기준(최상급 표현이 있으면 무엇으로 잰 것인지, 언제 기준인지)
        <input data-testid="question-criterion" value={criterion} onChange={(e) => setCriterion(e.target.value)} />
      </label>
      <label>
        근거 문장(자료에서 그대로 따온 문장)
        <textarea
          data-testid="question-evidence"
          rows={2}
          value={evidence}
          onChange={(e) => setEvidence(e.target.value)}
        />
      </label>
      <label>
        근거의 출처(자료를 어디서 가져왔는지)
        <input
          data-testid="question-evidence-source"
          value={evidenceSource}
          onChange={(e) => setEvidenceSource(e.target.value)}
        />
      </label>
      <div className="button-row">
        <button data-testid="question-save" type="submit" disabled={busy}>
          저장(초안)
        </button>
        {editing && (
          <button
            type="button"
            onClick={() => {
              reset();
              onDone();
            }}
          >
            고치기 그만두기
          </button>
        )}
      </div>
    </form>
  );
}
