import { formatKst } from "@/lib/time";

type MyRow = {
  question_id: string;
  position: number;
  body: string;
  choices: string[];
  my_choice: number | null;
  correct_choice?: number; // 정답 공개 시각 뒤에만 DB가 넣어 준다
};
export type MyAnswers = {
  status: "in_progress" | "submitted" | "late";
  score: number | null;
  reveal_at: string;
  revealed: boolean;
  rows: MyRow[];
};

// 제출한 응시의 내 답안과 점수. 정답 공개 시각 전에는 my-answer-row 안에 정답이나 맞고 틀림에 관한 글을 두지 않는다.
// (DB도 공개 전에는 correct_choice를 돌려주지 않는다.) [공고 §2.6.7]
export default function MyAnswersView({ my }: { my: MyAnswers }) {
  return (
    <>
      {!my.revealed && (
        <p className="muted">문항별 결과는 {formatKst(my.reveal_at)}(한국 시각) 뒤에 공개됩니다.</p>
      )}
      {my.status === "late" && <p className="muted">제한 시간이 지난 뒤 낸 답안이라 0점으로 처리되었습니다.</p>}
      <div data-testid="my-answers" className="my-answers">
        <p>
          내 점수: <span data-testid="my-score">{my.score ?? 0}</span>점 / {my.rows.length}문항
        </p>
        {my.rows.map((row) => (
          <div key={row.question_id} data-testid="my-answer-row" className="my-answer-row">
            <p className="question-text">
              {row.position}. {row.body}
            </p>
            <p>
              내 답:{" "}
              <span data-testid="my-choice">{row.my_choice ? row.choices[row.my_choice - 1] : "고르지 않음"}</span>
            </p>
            {my.revealed && row.correct_choice !== undefined && (
              <p>
                정답: <span data-testid="correct-choice">{row.choices[row.correct_choice - 1]}</span>
                {row.my_choice === row.correct_choice ? " (맞음)" : " (틀림)"}
              </p>
            )}
          </div>
        ))}
      </div>
    </>
  );
}
