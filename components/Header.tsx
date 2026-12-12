import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { getSessionInfo } from "@/lib/auth";
import LogoutButton from "./LogoutButton";

const ROLE_LABEL = { setter: "출제자", player: "응시자" } as const;

// 모든 화면의 공통 머리: 로그인 상태와 logout(로그인했을 때만). [설계 5.1, 5.2]
export default async function Header() {
  const supabase = await createClient();
  const { user, profile } = await getSessionInfo(supabase);

  return (
    <header className="site-header">
      <Link href="/" className="site-title">
        퀴즈 대회
      </Link>
      <nav className="site-auth">
        {user ? (
          <>
            <span>
              {profile ? `${profile.display_name} (${ROLE_LABEL[profile.role]})` : "역할 선택 전"}
            </span>
            {!profile && <Link href="/onboarding">역할 고르기</Link>}
            <LogoutButton />
          </>
        ) : (
          <Link href="/login">로그인</Link>
        )}
      </nav>
    </header>
  );
}
