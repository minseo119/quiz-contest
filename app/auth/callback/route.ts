import { NextResponse, type NextRequest } from "next/server";
import { createClient } from "@/lib/supabase/server";
import { getSessionInfo, pathAfterLogin } from "@/lib/auth";
import { SITE_URL } from "@/lib/site";

// 깃허브 인증 뒤 Supabase가 보내 주는 code를 세션으로 바꾸고, 배포 주소로 돌려보낸다. [설계 4.1]
// 이동할 곳은 이 파일이 정한 경로(/, /onboarding, /login)뿐이다. 요청의 next 같은 값을 따르지 않는다(열린 리디렉션 방지).
export async function GET(request: NextRequest) {
  const code = request.nextUrl.searchParams.get("code");
  if (!code) {
    return NextResponse.redirect(new URL("/login?error=github", SITE_URL));
  }

  const supabase = await createClient();
  const { error } = await supabase.auth.exchangeCodeForSession(code);
  if (error) {
    return NextResponse.redirect(new URL("/login?error=github", SITE_URL));
  }

  const { profile } = await getSessionInfo(supabase);
  return NextResponse.redirect(new URL(pathAfterLogin(profile), SITE_URL));
}
