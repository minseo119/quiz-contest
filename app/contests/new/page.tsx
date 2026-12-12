import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { getSessionInfo } from "@/lib/auth";
import ContestForm from "./ContestForm";

// /contests/new: 대회 개최. 출제자에게만 양식을 보인다(역할 때문에 막히는 동작은 숨김). [설계 2.2, PRD F-CON-1]
// 출제자인지는 DB 함수 qz_create_contest가 다시 확인한다.
export default async function NewContestPage() {
  const supabase = await createClient();
  const { user, profile } = await getSessionInfo(supabase);
  if (!user) redirect("/login");
  if (!profile) redirect("/onboarding");

  return (
    <section>
      <h1>대회 개최</h1>
      {profile.role === "setter" ? (
        <ContestForm />
      ) : (
        <p>대회는 출제자만 열 수 있습니다.</p>
      )}
    </section>
  );
}
