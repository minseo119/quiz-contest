import { NextResponse, type NextRequest } from "next/server";
import { createClient } from "@/lib/supabase/server";
import { toResultMessage } from "@/lib/rpc";
import { generateDrafts } from "@/lib/openrouter";
import { SITE_URL } from "@/lib/site";

// POST /api/ai-draft { contestId, sourceText } → AI 초안을 만들어 그 대회의 초안으로 저장한다. [설계 7.1]
// 모든 DB 호출은 로그인한 사용자의 권한(쿠키 세션)으로 한다. 소유자·시작 전·역할 검사는 DB 함수가 한다.
// 돌려주는 값: { ok: true, saved } | { ok: false, blocked } (규칙에 막힘) | { ok: false } (AI 실패)

export const maxDuration = 60;

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const MAX_SOURCE_LENGTH = 20_000;

// 다른 사이트에서 보낸 요청(CSRF)을 막는다. 쿠키의 SameSite=Lax에만 기대지 않는다. [허점 점검 1차 보안 8]
// - Content-Type이 application/json이어야 한다(다른 사이트의 form 전송은 이 형식을 쓸 수 없음).
// - Origin 헤더가 있어야 하고, 이 요청을 받은 주소 또는 배포 주소(SITE_URL)와 같아야 한다.
function isSameOriginJson(request: NextRequest): boolean {
  const contentType = request.headers.get("content-type") ?? "";
  if (!/^application\/json(\s*;|$)/i.test(contentType)) return false;
  const origin = request.headers.get("origin");
  return origin !== null && (origin === request.nextUrl.origin || origin === SITE_URL);
}

export async function POST(request: NextRequest) {
  if (!isSameOriginJson(request)) {
    return NextResponse.json({ ok: false, blocked: "막힘: 이 사이트에서 보낸 요청이 아님" }, { status: 403 });
  }
  let payload: unknown;
  try {
    payload = await request.json();
  } catch {
    return NextResponse.json({ ok: false, blocked: "막힘: 요청 형식이 틀림" }, { status: 400 });
  }
  const { contestId, sourceText } = (payload ?? {}) as { contestId?: unknown; sourceText?: unknown };
  if (typeof contestId !== "string" || !UUID_RE.test(contestId) || typeof sourceText !== "string") {
    return NextResponse.json({ ok: false, blocked: "막힘: 요청 형식이 틀림" }, { status: 400 });
  }
  if (sourceText.trim() === "") {
    return NextResponse.json({ ok: false, blocked: "막힘: 자료가 비어 있음" }, { status: 400 });
  }
  if (sourceText.length > MAX_SOURCE_LENGTH) {
    return NextResponse.json({ ok: false, blocked: `막힘: 자료는 ${MAX_SOURCE_LENGTH}자 이하여야 함` }, { status: 400 });
  }

  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    return NextResponse.json({ ok: false, blocked: "막힘: 로그인이 필요함" }, { status: 401 });
  }

  // 자료를 먼저 저장한다. 출제자가 아니거나, 자기 대회가 아니거나, 시작 뒤면 여기서 막히고 AI를 부르지 않는다.
  const saved = await supabase.rpc("qz_save_source", { p_contest_id: contestId, p_text: sourceText });
  if (saved.error) {
    return NextResponse.json({ ok: false, blocked: toResultMessage(saved.error.message) }, { status: 403 });
  }

  const result = await generateDrafts(sourceText);
  if (!result.ok) {
    return NextResponse.json({ ok: false }, { status: 502 });
  }

  let count = 0;
  for (const d of result.drafts) {
    const { error } = await supabase.rpc("qz_save_question", {
      p_contest_id: contestId,
      p_question_id: null,
      p_body: d.body,
      p_choices: d.choices,
      p_correct: d.correct,
      p_criterion: d.criterion,
      p_evidence: d.evidence,
      p_evidence_source: d.evidence_source,
      p_origin: "ai",
    });
    if (error) {
      const message = toResultMessage(error.message);
      if (count === 0) return NextResponse.json({ ok: false, blocked: message }, { status: 403 });
      break;
    }
    count += 1;
  }
  return NextResponse.json({ ok: true, saved: count });
}
