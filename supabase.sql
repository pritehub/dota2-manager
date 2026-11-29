-- =====================================================================
-- Dota 2 Esports Manager — Supabase schema
-- วางทั้งไฟล์ใน Supabase > SQL Editor > New query แล้วกด Run (รันซ้ำได้ ไม่พัง)
-- =====================================================================

-- 1) เซฟเกมส่วนตัว (1 แถวต่อผู้เล่น)
create table if not exists public.saves (
  user_id uuid primary key references auth.users(id) on delete cascade,
  data text not null,
  meta jsonb default '{}'::jsonb,
  updated_at timestamptz default now()
);
alter table public.saves enable row level security;
drop policy if exists "saves own select" on public.saves;
drop policy if exists "saves own insert" on public.saves;
drop policy if exists "saves own update" on public.saves;
drop policy if exists "saves own delete" on public.saves;
create policy "saves own select" on public.saves for select to authenticated using (auth.uid() = user_id);
create policy "saves own insert" on public.saves for insert to authenticated with check (auth.uid() = user_id);
create policy "saves own update" on public.saves for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "saves own delete" on public.saves for delete to authenticated using (auth.uid() = user_id);

-- 2) แอดมิน (คนที่อัปรูปเข้าคลังกลางได้)
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admins enable row level security;
drop policy if exists "admins read" on public.admins;
create policy "admins read" on public.admins for select to authenticated using (true);

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid())
$$;

-- 3) คลังรูปกลาง (ทุกคนที่ล็อกอินเห็น / แอดมินเขียนได้)
create table if not exists public.library (
  kind text not null,          -- t=โลโก้ทีม p=นักแข่ง h=ฮีโร่ i=ไอเทม adj=ปรับสัดส่วนฮีโร่
  key text not null,
  url text not null,           -- data URL ของรูป
  updated_by uuid default auth.uid(),
  updated_at timestamptz default now(),
  primary key (kind, key)
);
alter table public.library enable row level security;
drop policy if exists "library read" on public.library;
drop policy if exists "library insert" on public.library;
drop policy if exists "library update" on public.library;
drop policy if exists "library delete" on public.library;
create policy "library read" on public.library for select to authenticated using (true);
create policy "library insert" on public.library for insert to authenticated with check (public.is_admin());
create policy "library update" on public.library for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "library delete" on public.library for delete to authenticated using (public.is_admin());

-- 4) ตารางอันดับเพื่อน
create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  name text, team text, team_name text,
  season int, week int, titles int default 0, world_rank int, ovr int,
  updated_at timestamptz default now()
);
alter table public.profiles enable row level security;
drop policy if exists "profiles read" on public.profiles;
drop policy if exists "profiles insert" on public.profiles;
drop policy if exists "profiles update" on public.profiles;
create policy "profiles read" on public.profiles for select to authenticated using (true);
create policy "profiles insert" on public.profiles for insert to authenticated with check (auth.uid() = user_id);
create policy "profiles update" on public.profiles for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- =====================================================================
-- 5) หลังจากสมัครบัญชีในเกมแล้ว ให้ตั้งตัวเองเป็นแอดมิน:
--    เปลี่ยนอีเมลด้านล่างเป็นอีเมลของคุณ แล้วรันเฉพาะบรรทัดนี้
-- insert into public.admins (user_id) select id from auth.users where email = 'YOUR_EMAIL@example.com';
-- =====================================================================
