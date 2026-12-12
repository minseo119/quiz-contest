"use client";

import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";

// logout → signOut → 첫 화면. [설계 4.4]
export default function LogoutButton() {
  const router = useRouter();

  async function onLogout() {
    await createClient().auth.signOut();
    router.replace("/");
    router.refresh();
  }

  return (
    <button data-testid="logout" type="button" onClick={onLogout}>
      로그아웃
    </button>
  );
}
