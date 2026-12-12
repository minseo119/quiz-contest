import Link from "next/link";
import { notFound, redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { formatKst } from "@/lib/time";
import { UUID_RE } from "@/lib/ids";

type Row = {
  display_name: string;
  status: "in_progress" | "submitted" | "late";
  score: number | null;
  leave_count: number;
  started_at: string;
};

const STATUS: Record<Row["status"], string> = { in_progress: "미제출", submitted: "제출", late: "지각 제출" };

// /contests/[id]/attempts: 그 대회의 출제자가 보는 응시 목록. 응시마다 화면을 벗어난 횟수(leave-count). [공고 §2.2-8, §2.6.1]
// 출제자인지는 DB 함수 qz_contest_attempts가 확인한다.
export default async function AttemptsPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!UUID_RE.test(id)) notFound();

  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) redirect("/login");

  const [{ data: viewRows }, { data, error }] = await Promise.all([
    supabase.rpc("qz_contest_view", { p_contest_id: id }),
    supabase.rpc("qz_contest_attempts", { p_contest_id: id }),
  ]);
  const contest = (viewRows as { title: string }[] | null)?.[0];
  if (!contest) notFound();
  const rows = (data ?? []) as Row[];

  return (
    <section>
      <h1>{contest.title} 응시 목록</h1>
      <p>
        <Link href={`/contests/${id}`}>대회 화면으로</Link>
      </p>
      {error ? (
        <p>응시 목록은 그 대회의 출제자만 볼 수 있습니다.</p>
      ) : rows.length === 0 ? (
        <p>아직 응시가 없습니다.</p>
      ) : (
        <table className="table">
          <thead>
            <tr>
              <th>이름</th>
              <th>상태</th>
              <th>점수</th>
              <th>화면을 벗어난 횟수</th>
              <th>시작 시각</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r, i) => (
              <tr key={i}>
                <td>{r.display_name}</td>
                <td>{STATUS[r.status]}</td>
                <td>{r.score ?? "-"}</td>
                <td data-testid="leave-count">{r.leave_count}</td>
                <td>{formatKst(r.started_at)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </section>
  );
}
