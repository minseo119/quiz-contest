import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { UUID_RE } from "@/lib/ids";
import MyAnswersView, { type MyAnswers } from "@/components/MyAnswersView";

// /contests/[id]/my: 응시자 자신의 답안과 점수. qz_my_answers가 호출자의 응시만 돌려준다. [공고 §2.3-2·3, §2.6.7]
// 정답 공개 시각 전에는 my-answer-row 안에 정답이나 맞고 틀림에 관한 글을 두지 않는다.
// (DB도 공개 전에는 correct_choice를 돌려주지 않는다.)
export default async function MyAnswersPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!UUID_RE.test(id)) notFound();

  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) redirect("/login");

  const [{ data: viewRows }, { data }] = await Promise.all([
    supabase.rpc("qz_contest_view", { p_contest_id: id }),
    supabase.rpc("qz_my_answers", { p_contest_id: id }),
  ]);
  const contest = (viewRows as { title: string }[] | null)?.[0];
  if (!contest) notFound();
  const my = data as MyAnswers | null;

  return (
    <section>
      <h1>{contest.title} 내 답안</h1>
      <p>
        <Link href={`/contests/${id}`}>대회 화면으로</Link>
      </p>

      {!my ? (
        <p>이 대회에 응시하지 않았습니다.</p>
      ) : my.status === "in_progress" ? (
        <p>
          아직 답안을 내지 않았습니다. <Link href={`/contests/${id}/attempt`}>이어 풀기</Link>
        </p>
      ) : (
        <MyAnswersView my={my} />
      )}
    </section>
  );
}
