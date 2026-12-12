export type LeaderboardRow = { rank: number; display_name: string; score: number; elapsed: number };

// 순위표 표. rank, score, elapsed 안에는 숫자만 쓴다. [공고 §2.6.8]
export default function LeaderboardTable({ rows }: { rows: LeaderboardRow[] }) {
  return (
    <table className="table">
      <thead>
        <tr>
          <th>순위</th>
          <th>이름</th>
          <th>점수</th>
          <th>걸린 시간(초)</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((r, i) => (
          <tr key={i} data-testid="leaderboard-row">
            <td data-testid="rank">{r.rank}</td>
            <td data-testid="name">{r.display_name}</td>
            <td data-testid="score">{r.score}</td>
            <td data-testid="elapsed">{r.elapsed}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
