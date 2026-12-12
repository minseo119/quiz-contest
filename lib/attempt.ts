// qz_get_attempt가 돌려주는 응시 정보. 정답·판단 기준·근거·출처는 들어 있지 않다. [설계 3.x, 5.4]
export type AttemptChoice = { no: number; text: string }; // no: 섞기 전 선택지 번호(1~4)
export type AttemptQuestion = { question_id: string; position: number; body: string; choices: AttemptChoice[] };
export type AttemptStatus = "in_progress" | "submitted" | "late";
export type AttemptData = {
  attempt_id: string;
  status: AttemptStatus;
  started_at: string;
  deadline: string;
  server_now: string;
  leave_count: number;
  score: number | null;
  questions: AttemptQuestion[];
};

export const LATE_MESSAGE = "지각: 제한 시간이 지나 0점으로 처리됨";

/** 제출 결과의 result 글. [설계 5.6] */
export function submitMessage(status: AttemptStatus, score: number | null): string {
  if (status === "late") return LATE_MESSAGE;
  return `제출: 점수 ${score ?? 0}점`;
}

export function leaveMessage(count: number): string {
  return `응시 화면을 ${count}번 벗어났습니다. 이 횟수는 출제자에게 보입니다.`;
}
