"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";
import { toKstInput } from "@/lib/time";

// 시작 전의 대회 이름·시각 고치기. 시작 뒤에는 DB 함수 qz_update_contest가 「막힘」을 돌려준다. [PRD F-CON-6·7]
// 채점용 표지는 없다(공고 2.6절 목록에 없는 요소).
export default function ContestEditor({
  contestId,
  title,
  startsAt,
  endsAt,
  onResult,
}: {
  contestId: string;
  title: string;
  startsAt: string;
  endsAt: string;
  onResult: (message: string, notice?: string) => void;
}) {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [t, setT] = useState(title);
  const [starts, setStarts] = useState(toKstInput(startsAt));
  const [ends, setEnds] = useState(toKstInput(endsAt));
  const [busy, setBusy] = useState(false);

  async function onSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    const res = await callRpc(createClient(), "qz_update_contest", {
      p_id: contestId,
      p_title: t,
      p_starts: starts,
      p_ends: ends,
    });
    setBusy(false);
    if (!res.ok) {
      onResult(res.message);
      return;
    }
    onResult("", "대회 정보를 고쳤습니다.");
    setOpen(false);
    router.refresh();
  }

  if (!open) {
    return (
      <div>
        <button type="button" onClick={() => setOpen(true)}>
          대회 이름·시각 고치기
        </button>
      </div>
    );
  }

  return (
    <form onSubmit={onSubmit} className="form-stack narrow">
      <h2>대회 이름·시각 고치기</h2>
      <label>
        대회 이름
        <input value={t} onChange={(e) => setT(e.target.value)} />
      </label>
      <label>
        시작 시각(한국 시각)
        <input type="datetime-local" value={starts} onChange={(e) => setStarts(e.target.value)} />
      </label>
      <label>
        종료 시각(한국 시각)
        <input type="datetime-local" value={ends} onChange={(e) => setEnds(e.target.value)} />
      </label>
      <div className="button-row">
        <button type="submit" disabled={busy}>
          고친 값 저장
        </button>
        <button type="button" onClick={() => setOpen(false)}>
          그만두기
        </button>
      </div>
    </form>
  );
}
