"use client";

import { useState, type FormEvent } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/browser";
import { getSessionInfo, pathAfterLogin } from "@/lib/auth";
import { AUTH_CALLBACK_URL } from "@/lib/site";

export default function LoginForm({ githubFailed }: { githubFailed: boolean }) {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState(githubFailed ? "막힘: 깃허브 로그인을 마치지 못했습니다" : "");

  // 채점용 이메일 로그인. 가입 화면은 두지 않는다. [설계 4.2]
  async function onEmailLogin(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    setMessage("");
    const supabase = createClient();
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) {
      setMessage("막힘: 이메일 또는 비밀번호가 맞지 않습니다");
      setBusy(false);
      return;
    }
    const { profile } = await getSessionInfo(supabase);
    router.replace(pathAfterLogin(profile));
    router.refresh();
  }

  // 깃허브 로그인. 인증 뒤 배포 주소의 /auth/callback으로 돌아온다. [설계 4.1, 공고 B-7]
  async function onGithubLogin() {
    setBusy(true);
    setMessage("");
    const supabase = createClient();
    const { error } = await supabase.auth.signInWithOAuth({
      provider: "github",
      options: { redirectTo: AUTH_CALLBACK_URL },
    });
    if (error) {
      setMessage("막힘: 깃허브 로그인을 시작하지 못했습니다");
      setBusy(false);
    }
  }

  return (
    <div className="login-box">
      <form onSubmit={onEmailLogin} className="form-stack">
        <h2>이메일 로그인</h2>
        <label>
          이메일
          <input
            data-testid="login-email"
            type="email"
            autoComplete="username"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
          />
        </label>
        <label>
          비밀번호
          <input
            data-testid="login-password"
            type="password"
            autoComplete="current-password"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
          />
        </label>
        <button data-testid="login-submit" type="submit" disabled={busy}>
          로그인
        </button>
      </form>

      <div className="form-stack">
        <h2>깃허브 로그인</h2>
        <button data-testid="login-github" type="button" onClick={onGithubLogin} disabled={busy}>
          깃허브로 로그인
        </button>
      </div>

      {message && (
        <p role="alert" className="message">
          {message}
        </p>
      )}
    </div>
  );
}
