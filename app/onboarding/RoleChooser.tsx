"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { callRpc } from "@/lib/rpc";
import type { Role } from "@/lib/auth";

// 역할 선택 단추. 역할 저장과 「바꿀 수 없음」 판정은 DB 함수 qz_set_role이 한다. [PRD R-ROLE-2]
export default function RoleChooser() {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function choose(role: Role) {
    setBusy(true);
    setMessage("");
    const result = await callRpc(createClient(), "qz_set_role", { p_role: role });
    if (!result.ok) {
      setMessage(result.message);
      setBusy(false);
      return;
    }
    router.replace("/");
    router.refresh();
  }

  return (
    <div className="form-stack">
      <div className="button-row">
        <button type="button" onClick={() => choose("setter")} disabled={busy}>
          출제자
        </button>
        <button type="button" onClick={() => choose("player")} disabled={busy}>
          응시자
        </button>
      </div>
      {message && (
        <p role="alert" className="message">
          {message}
        </p>
      )}
    </div>
  );
}
