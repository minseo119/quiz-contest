"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";
import ResultMessage from "@/components/ResultMessage";

// 대회 개최 양식. 시각 칸의 값(예: 2026-12-15T09:00)을 바꾸지 않고 그대로 보내고,
// DB 함수(qz_parse_kst)가 한국 시각으로 읽는다. 브라우저의 시간대와 무관하다. [공고 §2.6.10, 설계 6장]
// 시작 시각이 지금 이후인지, 길이가 6분~24시간인지는 DB가 서버 시각으로 판정한다. [PRD F-CON-3·4]
export default function ContestForm() {
  const router = useRouter();
  const [title, setTitle] = useState("");
  const [starts, setStarts] = useState("");
  const [ends, setEnds] = useState("");
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState("");

  async function onSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    setResult("");
    const res = await callRpc<string>(createClient(), "qz_create_contest", {
      p_title: title,
      p_starts: starts,
      p_ends: ends,
    });
    if (!res.ok) {
      setResult(res.message);
      setBusy(false);
      return;
    }
    router.push(`/contests/${res.data}`);
  }

  return (
    <form onSubmit={onSubmit} className="form-stack narrow">
      <label>
        대회 이름
        <input data-testid="contest-title" value={title} onChange={(e) => setTitle(e.target.value)} />
      </label>
      <label>
        시작 시각(한국 시각)
        <input
          data-testid="contest-starts"
          type="datetime-local"
          value={starts}
          onChange={(e) => setStarts(e.target.value)}
        />
      </label>
      <label>
        종료 시각(한국 시각)
        <input
          data-testid="contest-ends"
          type="datetime-local"
          value={ends}
          onChange={(e) => setEnds(e.target.value)}
        />
      </label>
      <p className="muted">대회 길이는 6분 이상 24시간 이하여야 합니다.</p>
      <button data-testid="contest-save" type="submit" disabled={busy}>
        저장
      </button>
      <ResultMessage message={result} />
    </form>
  );
}
