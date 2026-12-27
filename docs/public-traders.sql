-- 公開的交易員紀錄：所有登入的人都可以看，只有指定的 Email 可以新增、修改和刪除。
-- 在 Supabase > SQL Editor 貼上全部內容，把 YOUR_LOGIN_EMAIL 改成你的登入 Email，按 Run 一次。可以重複執行。
-- 不會改動 journal_kv（你的個人紀錄）的資料或權限。
begin;

create table if not exists public.trader_editor (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.trader_editor enable row level security;
revoke all on public.trader_editor from public, anon, authenticated;
grant select on public.trader_editor to authenticated;
drop policy if exists "see own editor row" on public.trader_editor;
create policy "see own editor row" on public.trader_editor for select to authenticated
  using (user_id = (select auth.uid()));

create table if not exists public.trader_log (
  id uuid primary key default gen_random_uuid(),
  ref text not null unique default gen_random_uuid()::text check (length(ref) between 1 and 120), -- 固定編號，避免重複加入
  d date not null,
  kind text not null check (kind in ('act', 'view')),
  trader text not null check (length(btrim(trader)) between 1 and 60),
  sym text not null default '' check (length(sym) <= 20),
  act text not null default '' check (act in ('', '買入', '加倉', '減倉', '平倉', '做空', '回補', '觀察')),
  setup text not null default '' check (length(setup) <= 200),
  entry text not null default '' check (length(entry) <= 200),
  stop text not null default '' check (length(stop) <= 200),
  reason text not null default '' check (length(reason) <= 2000),
  obs text not null default '' check (length(obs) <= 2000),
  note text not null default '' check (length(note) <= 5000),
  src text not null default '' check (length(src) <= 300 and (src = '' or src like 'https://%')),
  created_at timestamptz not null default clock_timestamp(),
  check (case when kind = 'act' then sym <> '' and act <> '' else note <> '' end)
);
create index if not exists trader_log_d on public.trader_log (d);
alter table public.trader_log enable row level security;
revoke all on public.trader_log from public, anon, authenticated;
grant select, insert, update, delete on public.trader_log to authenticated;
drop policy if exists "everyone signed in reads" on public.trader_log;
create policy "everyone signed in reads" on public.trader_log for select to authenticated using (true);
drop policy if exists "editor inserts" on public.trader_log;
create policy "editor inserts" on public.trader_log for insert to authenticated
  with check (exists (select 1 from public.trader_editor e where e.user_id = (select auth.uid())));
drop policy if exists "editor updates" on public.trader_log;
create policy "editor updates" on public.trader_log for update to authenticated
  using (exists (select 1 from public.trader_editor e where e.user_id = (select auth.uid())))
  with check (exists (select 1 from public.trader_editor e where e.user_id = (select auth.uid())));
drop policy if exists "editor deletes" on public.trader_log;
create policy "editor deletes" on public.trader_log for delete to authenticated
  using (exists (select 1 from public.trader_editor e where e.user_id = (select auth.uid())));

-- 指定可以修改的人（帳戶必須已經存在）
do $$ begin
  insert into public.trader_editor (user_id)
    select id from auth.users where lower(email) = lower('YOUR_LOGIN_EMAIL') and email_confirmed_at is not null
    on conflict do nothing;
  if not exists (select 1 from public.trader_editor) then raise exception '找不到這個登入 Email，未有作出任何改動'; end if;
end $$;
commit;
notify pgrst, 'reload schema';
