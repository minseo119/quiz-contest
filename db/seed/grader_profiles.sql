-- 채점용 계정 5개의 qz_profiles 행 [공고 §4.2-1, 설계 4.2, PLAN T7]
-- 계정(auth.users)은 Supabase 대시보드에서 자동 확인(Auto Confirm)으로 만들었다. 비밀번호는 여기에 적지 않는다.
-- 사용자 번호는 Supabase(프로젝트 jvzyyjuizdtrvuqzogca)의 auth.users에서 조회한 값이다.
-- 이메일이 맞는 사용자에게만 넣고, 이미 행이 있으면 건너뛴다(역할은 바꾸지 않는다).
insert into public.qz_profiles (user_id, display_name, role)
select v.user_id, v.display_name, v.role
from (values
  ('ed719853-97ad-4815-8466-b43103325121'::uuid, 'haewoong150+setter1@gmail.com', '출제자1', 'setter'),
  ('ef20c3b8-bcbe-4625-bd97-25a1a4e6eeb1'::uuid, 'haewoong150+setter2@gmail.com', '출제자2', 'setter'),
  ('8907a758-1c49-4b92-add3-254457c7bd9e'::uuid, 'haewoong150+player1@gmail.com', '응시자1', 'player'),
  ('ac107d77-9973-4f84-8956-c6bf406e8011'::uuid, 'haewoong150+player2@gmail.com', '응시자2', 'player'),
  ('ded07eab-4c7a-4f3d-917e-b34ae6af3cdd'::uuid, 'haewoong150+player3@gmail.com', '응시자3', 'player')
) as v(user_id, email, display_name, role)
join auth.users u on u.id = v.user_id and u.email = v.email
on conflict (user_id) do nothing;
