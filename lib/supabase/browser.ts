import { createBrowserClient } from "@supabase/ssr";
import { supabaseEnv } from "./env";

// 클라이언트 컴포넌트에서 쓰는 Supabase 클라이언트(공개 키).
export function createClient() {
  const { url, key } = supabaseEnv();
  return createBrowserClient(url, key);
}
