// 응시 화면 이탈 감지. [설계 5.5, 공고 §2.2-8]
// 다른 탭(visibilitychange → hidden)이나 다른 창(window blur)으로 옮겨 가면 「벗어남」으로 보고 onLeave를 1번 부른다.
// 한 번 벗어나는 동안 두 이벤트가 함께 일어나도 1번만 센다. 화면이 다시 보이고(visible) 초점이 돌아온 뒤에만 다음 벗어남을 센다.
// 앱은 이탈을 막지 않고 기록만 한다.
export function startLeaveTracker(onLeave: () => void): () => void {
  let away = false;

  const leave = () => {
    if (away) return;
    away = true;
    onLeave();
  };
  const maybeBack = () => {
    if (document.visibilityState === "visible" && document.hasFocus()) away = false;
  };
  const onVisibility = () => {
    if (document.visibilityState === "hidden") leave();
    else maybeBack();
  };

  document.addEventListener("visibilitychange", onVisibility);
  window.addEventListener("blur", leave);
  window.addEventListener("focus", maybeBack);
  return () => {
    document.removeEventListener("visibilitychange", onVisibility);
    window.removeEventListener("blur", leave);
    window.removeEventListener("focus", maybeBack);
  };
}
