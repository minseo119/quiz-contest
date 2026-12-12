import type { SupabaseClient, User } from "@supabase/supabase-js";

export type Role = "setter" | "player";
export type Profile = { user_id: string; display_name: string; role: Role };

// 로그인한 사용자와 그 프로필. 프로필(역할)이 없으면 profile은 null이다.
// qz_profiles는 RLS로 자기 행만 읽힌다.
export async function getSessionInfo(
  supabase: SupabaseClient,
): Promise<{ user: User | null; profile: Profile | null }> {
  const { data: userData } = await supabase.auth.getUser();
  const user = userData.user;
  if (!user) return { user: null, profile: null };

  const { data } = await supabase
    .from("qz_profiles")
    .select("user_id, display_name, role")
    .eq("user_id", user.id)
    .maybeSingle();

  return { user, profile: (data as Profile | null) ?? null };
}

// 로그인 뒤 갈 곳: 역할이 없으면 /onboarding, 있으면 첫 화면. [설계 4.1-3]
export function pathAfterLogin(profile: Profile | null): string {
  return profile ? "/" : "/onboarding";
}
