"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";

export const AI_FAILED =
  "실패: AI 초안을 만들지 못했습니다. 아래 칸에 문항을 직접 입력하세요.";

// AI 초안 단추(ai-draft). 누르면 source-text의 자료로 초안을 만든다. [공고 §2.5-1, §2.6.4]
// 실패하면 result에 「실패」 글을 보이고 손으로 넣는 칸(question-body)으로 초점을 옮긴다. [설계 7.3]
export default function AiDraftButton({
  contestId,
  sourceText,
  onResult,
}: {
  contestId: string;
  sourceText: string;
  onResult: (message: string, notice?: string) => void;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);

  function fail() {
    onResult(AI_FAILED);
    document.querySelector<HTMLElement>('[data-testid="question-body"]')?.focus();
  }

  async function onClick() {
    setBusy(true);
    onResult("", "AI 초안을 만드는 중입니다. 1분까지 걸릴 수 있습니다.");
    try {
      const res = await fetch("/api/ai-draft", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ contestId, sourceText }),
      });
      const data = (await res.json().catch(() => null)) as
        | { ok: true; saved: number }
        | { ok: false; blocked?: string }
        | null;
      if (data?.ok) {
        onResult("", `AI 초안 ${data.saved}개를 저장했습니다. 내용을 확인하고 승인하세요.`);
        router.refresh();
      } else if (data && "blocked" in data && data.blocked?.startsWith("막힘")) {
        onResult(data.blocked);
      } else {
        fail();
      }
    } catch {
      fail();
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="form-stack">
      <h2>AI 초안</h2>
      <p className="muted">위 자료로 문항 초안을 최대 3개 만듭니다. 자료도 함께 저장됩니다.</p>
      <div>
        <button data-testid="ai-draft" type="button" onClick={onClick} disabled={busy}>
          {busy ? "만드는 중…" : "AI로 초안 만들기"}
        </button>
      </div>
    </div>
  );
}
