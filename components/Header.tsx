import Link from "next/link";

// 모든 화면의 공통 머리. 로그인 상태와 logout 단추는 T6(로그인)에서 더한다. [설계 5.1]
export default function Header() {
  return (
    <header className="site-header">
      <Link href="/" className="site-title">
        퀴즈 대회
      </Link>
    </header>
  );
}
