export type ContestStatus = "before" | "running" | "ended";

// 대회 상태 글. 상태는 DB가 서버 시각(now())으로 정한 값이다. [설계 6장]
export const STATUS_LABEL: Record<ContestStatus, string> = {
  before: "시작 전",
  running: "진행 중",
  ended: "끝남",
};
