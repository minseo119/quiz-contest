import "server-only";

// 오픈라우터로 문항 초안을 만든다. 서버 코드에서만 쓴다(키가 브라우저로 가지 않게). [설계 7장, 공고 §2.5]
// 키는 OPENROUTER_API_KEY 환경 변수로만 읽고, 오류 글에 키나 오픈라우터의 원문 응답을 담지 않는다.

/** 기본 모델 순서: 무료 모델만. 앞 모델이 실패하면 다음 모델로 넘어간다. */
export const DEFAULT_MODELS = ["nvidia/nemotron-3.5-super-vl:free", "google/gemma-4-26b-a4b-it:free"];

/** 모델 하나의 응답을 기다리는 최대 시간(밀리초). 두 모델을 다 써도 route의 maxDuration(60초) 안에 끝난다. */
export const MODEL_TIMEOUT_MS = 25_000;

/** 한 번에 만드는 초안 수의 최대값. [설계 7.2] */
export const MAX_DRAFTS = 3;

const ENDPOINT = "https://openrouter.ai/api/v1/chat/completions";

export type Draft = {
  body: string;
  choices: [string, string, string, string];
  correct: number;
  criterion: string;
  evidence: string;
  evidence_source: string;
};

export type DraftResult = { ok: true; model: string; drafts: Draft[] } | { ok: false };

/**
 * 쓸 모델 목록. OPENROUTER_MODEL에 쉼표로 모델 ID를 적으면 그 순서를 쓰고, 비어 있으면 DEFAULT_MODELS를 쓴다.
 * 어느 경우든 「:free」로 끝나는 무료 모델만 남긴다.
 */
export function modelList(envValue = process.env.OPENROUTER_MODEL): string[] {
  const fromEnv = (envValue ?? "")
    .split(",")
    .map((m) => m.trim())
    .filter((m) => m.endsWith(":free"));
  return fromEnv.length > 0 ? fromEnv : DEFAULT_MODELS;
}

export function buildPrompt(sourceText: string): string {
  return [
    "너는 한국어 4지선다 퀴즈 출제를 돕는다. 아래 [자료]만 보고 문항 초안을 최대 3개 만든다.",
    "규칙:",
    "1. evidence(근거 문장)는 [자료] 안의 문장을 한 글자도 바꾸지 말고 그대로 복사한다.",
    "2. evidence_source(근거의 출처)는 자료를 어디서 가져왔는지 적는다. 자료에 출처가 없으면 \"출제자가 준 대회 자료\"라고 적는다.",
    "3. 본문이나 선택지에 「가장」「최초」「최고」「제일」「최대」「최소」를 쓰면 criterion(판단 기준)에 무엇으로 잰 것인지, 언제 기준인지 적는다. 쓰지 않았으면 빈 글로 둔다.",
    "4. choices는 서로 다른 선택지 4개이고, correct는 정답 선택지의 번호(1~4)이다.",
    "5. 숫자(수치, 순위, 연도)는 자료에 있는 그대로 쓴다.",
    "응답은 설명 없이 JSON 배열 하나만 쓴다. 형식:",
    '[{"body":"문항 본문","choices":["선택지1","선택지2","선택지3","선택지4"],"correct":1,"criterion":"","evidence":"자료의 문장 그대로","evidence_source":"출처"}]',
    "",
    "[자료]",
    sourceText,
  ].join("\n");
}

function str(value: unknown, max: number): string | null {
  if (typeof value !== "string") return null;
  const t = value.trim();
  return t.length > 0 && t.length <= max ? t : null;
}

/** 모델이 준 글에서 초안 배열을 꺼내 형식을 검사한다. 형식이 맞는 것만, 최대 MAX_DRAFTS개 돌려준다. */
export function parseDrafts(text: string): Draft[] {
  let raw = text.trim();
  const fence = raw.match(/```(?:json)?\s*([\s\S]*?)```/);
  if (fence) raw = fence[1].trim();

  let data: unknown;
  try {
    data = JSON.parse(raw);
  } catch {
    const start = raw.indexOf("[");
    const end = raw.lastIndexOf("]");
    if (start < 0 || end <= start) return [];
    try {
      data = JSON.parse(raw.slice(start, end + 1));
    } catch {
      return [];
    }
  }
  if (data && typeof data === "object" && !Array.isArray(data)) {
    const inner = (data as Record<string, unknown>).questions ?? (data as Record<string, unknown>).drafts;
    data = inner;
  }
  if (!Array.isArray(data)) return [];

  const drafts: Draft[] = [];
  for (const item of data) {
    if (!item || typeof item !== "object") continue;
    const o = item as Record<string, unknown>;
    const body = str(o.body, 1000);
    const evidence = str(o.evidence, 2000);
    const evidenceSource = str(o.evidence_source, 300);
    const correct = Number(o.correct);
    const choices = Array.isArray(o.choices) ? o.choices.map((c) => str(c, 300)) : [];
    if (!body || !evidence || !evidenceSource) continue;
    if (!Number.isInteger(correct) || correct < 1 || correct > 4) continue;
    if (choices.length !== 4 || choices.some((c) => c === null)) continue;
    const criterion = typeof o.criterion === "string" ? o.criterion.trim().slice(0, 500) : "";
    drafts.push({
      body,
      choices: choices as [string, string, string, string],
      correct,
      criterion,
      evidence,
      evidence_source: evidenceSource,
    });
    if (drafts.length >= MAX_DRAFTS) break;
  }
  return drafts;
}

async function callModel(apiKey: string, model: string, prompt: string): Promise<Draft[]> {
  const res = await fetch(ENDPOINT, {
    method: "POST",
    headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      model,
      messages: [{ role: "user", content: prompt }],
      temperature: 0.3,
    }),
    signal: AbortSignal.timeout(MODEL_TIMEOUT_MS),
  });
  if (!res.ok) throw new Error(`status ${res.status}`);
  const json = (await res.json()) as { choices?: { message?: { content?: unknown } }[] };
  const content = json.choices?.[0]?.message?.content;
  if (typeof content !== "string") throw new Error("no content");
  const drafts = parseDrafts(content);
  if (drafts.length === 0) throw new Error("no valid drafts");
  return drafts;
}

/** 모델을 차례로 불러, 형식이 맞는 초안이 나온 첫 모델의 결과를 돌려준다. 모두 실패하면 { ok: false }. */
export async function generateDrafts(sourceText: string): Promise<DraftResult> {
  const apiKey = process.env.OPENROUTER_API_KEY;
  if (!apiKey) {
    console.error("[ai-draft] OPENROUTER_API_KEY가 없음");
    return { ok: false };
  }
  const prompt = buildPrompt(sourceText);
  for (const model of modelList()) {
    try {
      const drafts = await callModel(apiKey, model, prompt);
      return { ok: true, model, drafts };
    } catch (error) {
      // 원문 응답이나 키는 남기지 않는다. 모델 이름과 실패 종류만 남긴다.
      const kind = error instanceof Error ? error.name === "TimeoutError" ? "timeout" : error.message : "unknown";
      console.error(`[ai-draft] ${model} 실패: ${kind}`);
    }
  }
  return { ok: false };
}
