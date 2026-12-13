// 고치기 전 DB 정의(db/schema.sql)를 로컬 PGlite에 올려 사례 2~5의 동작을 다시 확인함
// 쓰는 법: node repro-prefix.mjs db/schema.sql
import { PGlite } from '@electric-sql/pglite';
import fs from 'fs';

const db = new PGlite();
await db.exec(`
create role anon nologin; create role authenticated nologin; create role service_role nologin;
create schema auth;
create table auth.users (id uuid primary key, email text, raw_user_meta_data jsonb default '{}'::jsonb);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(nullif(current_setting('request.jwt.claims', true),'')::jsonb->>'sub','')::uuid $$;
grant usage on schema auth to anon, authenticated; grant execute on function auth.uid() to anon, authenticated;
grant usage on schema public to anon, authenticated;
`);
await db.exec(fs.readFileSync(process.argv[2], 'utf8'));

const SETTER = '11111111-1111-1111-1111-111111111111';
await db.exec(`
insert into auth.users (id, email) values ('${SETTER}', 'setter@example.test');
insert into public.qz_profiles (user_id, display_name, role) values ('${SETTER}', '출제자 시험', 'setter');
`);

const SOURCE = '남산의 높이는 1947미터이다.\n가나다. 둘째 줄의 근거 문장이 있다. 라마바\n셋째 줄.';

async function asSetter(tx) {
  await tx.exec(`set local role authenticated`);
  await tx.query(`select set_config('request.jwt.claims', $1, true)`, [JSON.stringify({ sub: SETTER, role: 'authenticated' })]);
}

async function makeContest(tx) {
  const r = await tx.query(`select public.qz_create_contest('시험 대회', to_char(now() + interval '1 day', 'YYYY-MM-DD HH24:MI') , to_char(now() + interval '1 day 1 hour', 'YYYY-MM-DD HH24:MI')) as id`);
  const id = r.rows[0].id;
  await tx.query(`select public.qz_save_source($1, $2)`, [id, SOURCE]);
  return id;
}

const base = {
  body: '남산의 높이는?',
  choices: ['1947미터', '100미터', '200미터', '300미터'],
  criterion: null,
  evidence: '남산의 높이는 1947미터이다.',
  evidence_source: '시험 자료',
};

async function approveCase(label, over) {
  const q = { ...base, ...over };
  let result;
  try {
    await db.transaction(async (tx) => {
      await asSetter(tx);
      const cid = await makeContest(tx);
      const r = await tx.query(`select public.qz_save_question($1, null, $2, $3::text[], 1, $4, $5, $6, 'manual') as id`,
        [cid, q.body, q.choices, q.criterion, q.evidence, q.evidence_source]);
      await tx.query(`select public.qz_approve_question($1)`, [r.rows[0].id]);
      const a = await tx.query(`select approved from public.qz_questions where id = $1`, [r.rows[0].id]);
      result = a.rows[0].approved ? '승인됨' : '승인 안 됨';
      throw new Error('__rollback__');
    });
  } catch (e) {
    if (e.message !== '__rollback__') result = e.message;
  }
  console.log(`${label} → ${result}`);
}

console.log('== 사례 2: 승인 조건 검사의 빈칸 처리 ==');
await approveCase('2-1 판단 기준 = 탭', { body: '가장 높은 산의 높이는?', criterion: '\t' });
await approveCase('2-2 판단 기준 = 전각 공백', { body: '가장 높은 산의 높이는?', criterion: '　' });
await approveCase('2-3 근거의 출처 = 탭', { evidence_source: '\t' });
await approveCase('2-4 근거 문장 = 줄바꿈 한 글자', { evidence: '\n' });
await approveCase('2-5 선택지 「1947미터」와 「1947미터+탭」', { choices: ['1947미터', '1947미터\t', '100미터', '200미터'] });
await approveCase('2-6 선택지 하나 = 전각 공백', { choices: ['1947미터', '　', '100미터', '200미터'] });

console.log('== 사례 3: 근거 문장 앞뒤의 줄바꿈 ==');
await approveCase('3-1 근거 = 줄바꿈+자료 줄 중간의 문장+줄바꿈', { evidence: '\n둘째 줄의 근거 문장이 있다.\n' });
await approveCase('3-2 대조: 근거 = 반각 공백+같은 문장+반각 공백', { evidence: ' 둘째 줄의 근거 문장이 있다. ' });

console.log('== 사례 4: 외부인(anon)이 qz_contests의 setter_id를 읽음 ==');
{
  await db.transaction(async (tx) => {
    await asSetter(tx);
    await makeContest(tx);
    await tx.exec(`reset role`);
    await tx.exec(`set local role anon`);
    await tx.query(`select set_config('request.jwt.claims', '', true)`);
    try {
      const r = await tx.query(`select setter_id from public.qz_contests`);
      console.log(`4-1 anon으로 select setter_id from qz_contests → ${r.rows.length}행, setter_id 보임=${r.rows.length > 0 && r.rows[0].setter_id !== null}`);
    } catch (e) {
      console.log(`4-1 anon으로 select setter_id from qz_contests → ${e.message}`);
    }
    await tx.rollback();
  });
}

console.log('== 사례 5: 자료 길이 상한 ==');
{
  await db.transaction(async (tx) => {
    await asSetter(tx);
    const cid = await makeContest(tx);
    try {
      await tx.query(`select public.qz_save_source($1, $2)`, [cid, '가'.repeat(1000000)]);
      const r = await tx.query(`select char_length(source_text) as n from public.qz_contest_sources where contest_id = $1`, [cid]);
      console.log(`5-1 qz_save_source에 100만 자 → 저장됨 (저장된 글자 수 ${r.rows[0].n})`);
    } catch (e) {
      console.log(`5-1 qz_save_source에 100만 자 → ${e.message}`);
    }
    await tx.rollback();
  });
}
