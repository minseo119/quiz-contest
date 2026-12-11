// 화면에 보이는 시각은 모두 한국 시각으로 보인다. [설계 6장, PRD N-12]
// 판정(시작 전인지, 진행 중인지 등)은 DB의 now()가 맡으므로 이 파일은 표시만 한다.

const KST_FORMAT = new Intl.DateTimeFormat("ko-KR", {
  timeZone: "Asia/Seoul",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  hour12: false,
});

/** DB에서 받은 시각(ISO 글 또는 Date)을 한국 시각 글로 바꾼다. 예: 「2026. 12. 15. 09:00」 */
export function formatKst(value: string | Date): string {
  const date = typeof value === "string" ? new Date(value) : value;
  if (Number.isNaN(date.getTime())) {
    return "";
  }
  return KST_FORMAT.format(date);
}
