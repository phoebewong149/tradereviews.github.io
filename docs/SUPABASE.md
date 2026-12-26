# 雲端登入與同步設定（Supabase）

1. 到 https://supabase.com 建立免費專案。
2. 打開 **SQL Editor**，貼上並執行：

```sql
create table public.journal_kv (
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  key text not null,
  value jsonb,
  deleted boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, key)
);
create index on public.journal_kv (user_id, updated_at);

create or replace function public.touch_updated_at() returns trigger language plpgsql as $$
begin new.updated_at = clock_timestamp(); return new; end $$;
create trigger journal_kv_touch before insert or update on public.journal_kv
for each row execute function public.touch_updated_at();

alter table public.journal_kv enable row level security;
create policy "own rows" on public.journal_kv for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
```

3. **Authentication → Providers → Email**：保持開啟。
4. **Authentication → URL Configuration**：Site URL 填你的 GitHub Pages 網址。
5. 建好自己的帳戶後，可在 **Authentication → Providers → Email** 關閉 "Allow new users to sign up"，防止別人註冊。
6. **Project Settings → API**：複製 `Project URL` 和 `anon public` key，填入 `index.html` 的 `SUPABASE_URL` 和 `SUPABASE_ANON_KEY`。千萬不要填 `service_role` key。

## 同步規則
- 會同步：成交、日誌、標籤、筆記、圖片、新股紀錄、設定，以及匯入時的原始檔案（壓縮後儲存，鍵名 `file:<內容雜湊>`，同一個檔案只存一次，上限 15 MB）。
- 不會同步：Twelve Data key、下載過的股價資料、畫面篩選。
- 每一天的日誌、每篇筆記、每張圖片都是獨立項目，以「最後儲存者優先」；但日誌文字上載前會先與雲端版本合併，兩部電腦都改過同一格時，兩段都會保留。設定會逐項合併，新股和外匯紀錄逐筆合併。
- 新電腦第一次登入會先完成下載才顯示內容，空白設定不會蓋過雲端。
- 未同步的本地修改會優先保留，網絡恢復後自動上傳。其他電腦每 20 秒或切回分頁時自動更新。
- 登出會先上載，再清除該電腦上的資料。用另一個帳戶登入時，不會帶入上一個帳戶的資料。
