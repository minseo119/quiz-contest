"use client";

import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";
import ResultMessage from "./ResultMessage";

// 대회 화면 가운데 응시자에게 보이는 부분. [설계 2.2, 5.2, 5.3]
// - 이 대회 응시가 없으면 start-attempt. 시작 전·끝난 뒤·문항 수가 안 맞으면 누를 때 DB가 「막힘」을 돌려준다.
// - 이미 시작한 응시가 있으면 start-attempt를 두지 않고 「이어 풀기」 링크(표지 없음)를 둔다.
// - 제출했으면 내 답안 화면으로 가는 my-answers-link를 둔다. [공고 §2.6.7]
export default function PlayerPanel({
  contestId,
  attemptStatus,
}: {
  contestId: string;
  attemptStatus: string | null;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState("");

  async function onStart() {
    setBusy(true);
    setResult("");
    const res = await callRpc<string>(createClient(), "qz_start_attempt", { p_contest_id: contestId });
    if (!res.ok) {
      setResult(res.message);
      setBusy(false);
      return;
    }
    router.push(`/contests/${contestId}/attempt`);
  }

  return (
    <div className="form-stack player-panel">
      <h2>응시</h2>
      {attemptStatus === null && (
        <>
          <p className="muted">
            응시는 한 번만 할 수 있고, 시작하면 제한 시간 5분이 흐릅니다. 시작한 뒤에는 다시 응시할 수 없습니다.
          </p>
          <div>
            <button data-testid="start-attempt" type="button" onClick={onStart} disabled={busy}>
              응시 시작
            </button>
          </div>
        </>
      )}
      {attemptStatus === "in_progress" && (
        <p>
          <Link href={`/contests/${contestId}/attempt`}>이어 풀기</Link>
        </p>
      )}
      {(attemptStatus === "submitted" || attemptStatus === "late") && (
        <p>
          {attemptStatus === "late" ? "지각 제출로 답안을 냈습니다." : "답안을 냈습니다."}{" "}
          <Link data-testid="my-answers-link" href={`/contests/${contestId}/my`}>
            내 답안
          </Link>
        </p>
      )}
      <ResultMessage message={result} />
    </div>
  );
}
