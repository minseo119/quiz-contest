"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";

// 대회의 자료 칸(source-text)과 따로 저장하는 단추(source-save). [공고 §2.6.4, PRD F-SRC-1~4]
// 저장은 DB 함수 qz_save_source가 하며, 시작 뒤이거나 자기 대회가 아니면 「막힘」을 돌려준다.
export default function SourceEditor({
  contestId,
  initialText,
  onResult,
}: {
  contestId: string;
  initialText: string;
  onResult: (message: string, notice?: string) => void;
}) {
  const router = useRouter();
  const [text, setText] = useState(initialText);
  const [busy, setBusy] = useState(false);

  async function onSave() {
    setBusy(true);
    const res = await callRpc(createClient(), "qz_save_source", { p_contest_id: contestId, p_text: text });
    setBusy(false);
    if (!res.ok) {
      onResult(res.message);
      return;
    }
    onResult("", "자료를 저장했습니다.");
    router.refresh();
  }

  return (
    <div className="form-stack">
      <h2>대회 자료</h2>
      <p className="muted">문항의 근거 문장은 이 자료에 글자 그대로 있어야 승인할 수 있습니다.</p>
      <textarea
        data-testid="source-text"
        rows={8}
        value={text}
        onChange={(e) => setText(e.target.value)}
      />
      <div>
        <button data-testid="source-save" type="button" onClick={onSave} disabled={busy}>
          자료 저장
        </button>
      </div>
    </div>
  );
}
