// 모든 화면의 공통 아래쪽. 로그인하지 않은 첫 화면에도 보인다. [공고 §2.6.9, PRD F-FOOT-1~4]

// 제출자 학번 끝 4자리와 이름. 비밀 값이 아니므로 상수로 둔다. [설계 1.3]
const SUBMITTER = "1914 강민서";

// Vercel이 빌드할 때 넣는 커밋 번호의 앞 7자리. 로컬처럼 값이 없으면 「local」을 보인다.
const BUILD_SHA = (process.env.NEXT_PUBLIC_VERCEL_GIT_COMMIT_SHA ?? "").slice(0, 7) || "local";

export default function Footer() {
  return (
    <footer className="site-footer">
      <span data-testid="build-sha">{BUILD_SHA}</span>
      <span data-testid="submitter">{SUBMITTER}</span>
    </footer>
  );
}
