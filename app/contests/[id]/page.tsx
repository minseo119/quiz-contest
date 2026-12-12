import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { formatKst } from "@/lib/time";
import { STATUS_LABEL, type ContestStatus } from "@/lib/contest";
import { QUESTION_COLUMNS, type Question } from "@/lib/question";
import OwnerPanel from "@/components/OwnerPanel";
import PlayerPanel from "@/components/PlayerPanel";
import { getSessionInfo } from "@/lib/auth";

type ContestView = {
  id: string;
  title: string;
  starts_at: string;
  ends_at: string;
  server_now: string;
  reveal_at: string;
  status: ContestStatus;
  approved_count: number;
  is_owner: boolean;
  my_attempt_status: string | null;
};

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// /contests/[id]: 대회 화면. 대회 정보와 leaderboard-link는 누구나(외부인 포함) 본다.
// 자료·문항·승인은 그 대회의 출제자에게만 보인다(문항은 RLS로도 출제자만 읽음). [설계 5.1~5.3, PRD R-VIS-14]
export default async function ContestPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!UUID_RE.test(id)) notFound();

  const supabase = await createClient();
  const [{ profile }, { data, error }] = await Promise.all([
    getSessionInfo(supabase),
    supabase.rpc("qz_contest_view", { p_contest_id: id }),
  ]);
  const contest = (data as ContestView[] | null)?.[0];
  if (error || !contest) notFound();

  let sourceText = "";
  let questions: Question[] = [];
  if (contest.is_owner) {
    const [src, qs] = await Promise.all([
      supabase.from("qz_contest_sources").select("source_text").eq("contest_id", id).maybeSingle(),
      supabase
        .from("qz_questions")
        .select(QUESTION_COLUMNS)
        .eq("contest_id", id)
        .order("created_at", { ascending: true }),
    ]);
    sourceText = (src.data as { source_text: string } | null)?.source_text ?? "";
    questions = (qs.data ?? []) as Question[];
  }

  return (
    <section className="contest-page">
      <h1>{contest.title}</h1>
      <dl className="contest-info">
        <dt>상태</dt>
        <dd>
          <span className={`status status-${contest.status}`}>{STATUS_LABEL[contest.status]}</span>
        </dd>
        <dt>시작 시각</dt>
        <dd>{formatKst(contest.starts_at)} (한국 시각)</dd>
        <dt>종료 시각</dt>
        <dd>{formatKst(contest.ends_at)} (한국 시각)</dd>
        <dt>승인된 문항</dt>
        <dd>{contest.approved_count}개</dd>
      </dl>

      <p className="link-row">
        <Link data-testid="leaderboard-link" href={`/contests/${id}/leaderboard`}>
          순위표
        </Link>
        {contest.is_owner && <Link href={`/contests/${id}/attempts`}>응시 목록</Link>}
      </p>

      {/* 응시자에게만: 응시 시작 또는 이어 풀기. 역할이 없거나 출제자면 숨긴다. [설계 2.2] */}
      {profile?.role === "player" && (
        <PlayerPanel contestId={id} attemptStatus={contest.my_attempt_status} />
      )}

      {contest.is_owner && (
        <OwnerPanel
          contestId={id}
          title={contest.title}
          startsAt={contest.starts_at}
          endsAt={contest.ends_at}
          sourceText={sourceText}
          questions={questions}
        />
      )}
    </section>
  );
}
