import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { getSessionInfo } from "@/lib/auth";
import { formatKst } from "@/lib/time";
import { STATUS_LABEL, type ContestStatus } from "@/lib/contest";

type ContestRow = { id: string; title: string; starts_at: string; ends_at: string; status: ContestStatus };

// 첫 화면: 대회 목록. 시작 전·진행 중·끝난 대회를 모두, 쪽 나누기 없이 보인다. [공고 §2.6.1, PRD F-HOME-1~7]
export default async function HomePage() {
  const supabase = await createClient();
  const [{ profile }, { data, error }] = await Promise.all([
    getSessionInfo(supabase),
    supabase.rpc("qz_list_contests"),
  ]);
  const contests = (data ?? []) as ContestRow[];

  return (
    <section>
      <div className="page-head">
        <h1>대회 목록</h1>
        {profile?.role === "setter" && (
          <Link data-testid="contest-new" href="/contests/new" className="button-link">
            대회 개최
          </Link>
        )}
      </div>

      {error ? (
        <p className="message">대회 목록을 불러오지 못했습니다.</p>
      ) : contests.length === 0 ? (
        <p>아직 대회가 없습니다.</p>
      ) : (
        <ul className="contest-list">
          {contests.map((c) => (
            <li key={c.id}>
              <Link data-testid="contest-link" href={`/contests/${c.id}`}>
                {c.title}
              </Link>
              <span className={`status status-${c.status}`}>{STATUS_LABEL[c.status]}</span>
              <span className="muted">
                {formatKst(c.starts_at)} ~ {formatKst(c.ends_at)}
              </span>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}
