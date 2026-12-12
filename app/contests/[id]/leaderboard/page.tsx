import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { UUID_RE } from "@/lib/ids";
import LeaderboardTable, { type LeaderboardRow } from "@/components/LeaderboardTable";


// /contests/[id]/leaderboard: 순위표. 외부인도 본다. 제한 시간 안에 낸 응시만, 순위·이름·점수·걸린 시간(초)만.
// 동점(점수와 걸린 시간이 모두 같음)은 같은 순위, 다음 순위는 그 인원만큼 건너뜀 — DB의 rank()가 정한다. [공고 §2.3-4, §2.6.8]
// rank, score, elapsed 안에는 숫자만 쓴다.
export default async function LeaderboardPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!UUID_RE.test(id)) notFound();

  const supabase = await createClient();
  const [{ data: viewRows }, { data, error }] = await Promise.all([
    supabase.rpc("qz_contest_view", { p_contest_id: id }),
    supabase.rpc("qz_leaderboard", { p_contest_id: id }),
  ]);
  const contest = (viewRows as { title: string }[] | null)?.[0];
  if (!contest) notFound();
  const rows = (data ?? []) as LeaderboardRow[];

  return (
    <section>
      <h1>{contest.title} 순위표</h1>
      <p>
        <Link href={`/contests/${id}`}>대회 화면으로</Link>
      </p>
      {error ? (
        <p className="message">순위표를 불러오지 못했습니다.</p>
      ) : rows.length === 0 ? (
        <p>아직 제한 시간 안에 낸 답안이 없습니다.</p>
      ) : (
        <LeaderboardTable rows={rows} />
      )}
    </section>
  );
}
