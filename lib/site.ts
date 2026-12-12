// 배포 주소. 깃허브 로그인 뒤 돌아올 주소(redirectTo)와 콜백의 이동 주소에 쓴다. [설계 4.1, 공고 B-7]
// Supabase Auth의 Site URL·Redirect URLs에 같은 주소가 등록되어 있어야 한다.
export const SITE_URL = "https://quiz-contest-beta.vercel.app";

export const AUTH_CALLBACK_URL = `${SITE_URL}/auth/callback`;
