import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { getSessionInfo, pathAfterLogin } from "@/lib/auth";
import LoginForm from "./LoginForm";

// /login: 비로그인 사용자만. 로그인한 사용자는 갈 곳으로 보낸다. [설계 5.1, 5.2]
export default async function LoginPage({
  searchParams,
}: {
  searchParams: Promise<{ error?: string }>;
}) {
  const supabase = await createClient();
  const { user, profile } = await getSessionInfo(supabase);
  if (user) redirect(pathAfterLogin(profile));

  const { error } = await searchParams;
  return (
    <section>
      <h1>로그인</h1>
      <LoginForm githubFailed={error === "github"} />
    </section>
  );
}
