import { notFound, redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import AttemptView from "@/components/AttemptView";
import type { AttemptData } from "@/lib/attempt";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// /contests/[id]/attempt: 응시한 응시자의 응시 화면. 응시는 qz_get_attempt로 읽는다(자기 응시만).
// 새로고침이나 다시 들어와도 같은 응시를 같은 순서로 이어 푼다. [공고 §2.2-4, PRD R-ATT-4]
export default async function AttemptPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!UUID_RE.test(id)) notFound();

  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) redirect("/login");

  const [{ data: viewRows }, { data, error }] = await Promise.all([
    supabase.rpc("qz_contest_view", { p_contest_id: id }),
    supabase.rpc("qz_get_attempt", { p_contest_id: id }),
  ]);
  const contest = (viewRows as { title: string }[] | null)?.[0];
  if (!contest) notFound();
  const attempt = data as AttemptData | null;
  if (error || !attempt) redirect(`/contests/${id}`);

  return (
    <section>
      <h1>{contest.title} 응시</h1>
      <AttemptView contestId={id} initial={attempt} />
    </section>
  );
}
