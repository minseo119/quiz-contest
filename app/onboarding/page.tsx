import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { getSessionInfo } from "@/lib/auth";
import RoleChooser from "./RoleChooser";

// /onboarding: 역할이 없는 로그인 사용자만. 비로그인은 /login, 역할이 있으면 /로 보낸다. [설계 4.3]
export default async function OnboardingPage() {
  const supabase = await createClient();
  const { user, profile } = await getSessionInfo(supabase);
  if (!user) redirect("/login");
  if (profile) redirect("/");

  return (
    <section>
      <h1>역할 선택</h1>
      <p>출제자 또는 응시자 가운데 하나를 고르세요.</p>
      <p>
        <strong>한 번 고르면 바꿀 수 없습니다.</strong>
      </p>
      <RoleChooser />
    </section>
  );
}
