// 브라우저에 보여도 되는 값만 쓴다. Supabase secret 키는 이 앱에서 쓰지 않는다. [설계 1.3, CLAUDE.md 규칙 4]
export function supabaseEnv() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) {
    throw new Error("NEXT_PUBLIC_SUPABASE_URL 또는 NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY가 없습니다.");
  }
  return { url, key };
}
