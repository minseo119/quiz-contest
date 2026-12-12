import type { SupabaseClient } from "@supabase/supabase-js";

export const GENERIC_BLOCKED = "막힘: 요청을 처리하지 못했습니다";

export type RpcResult<T> = { ok: true; data: T } | { ok: false; message: string };

// DB 함수의 오류 글을 화면의 result 글로 바꾼다. [설계 2.3, 5.6, PRD N-9]
// 「막힘」으로 시작하면 DB가 준 까닭을 그대로 보이고, 그 밖의 오류(SQL·권한·네트워크)는 내용을 감춘다.
export function toResultMessage(raw: string | null | undefined): string {
  const text = (raw ?? "").trim();
  return text.startsWith("막힘") ? text : GENERIC_BLOCKED;
}

// DB 함수(qz_…)를 부르고 결과를 { ok, data } 또는 { ok: false, message }로 돌려준다.
export async function callRpc<T = unknown>(
  supabase: SupabaseClient,
  fn: string,
  args?: Record<string, unknown>,
): Promise<RpcResult<T>> {
  try {
    const { data, error } = await supabase.rpc(fn, args);
    if (error) return { ok: false, message: toResultMessage(error.message) };
    return { ok: true, data: data as T };
  } catch {
    return { ok: false, message: GENERIC_BLOCKED };
  }
}
