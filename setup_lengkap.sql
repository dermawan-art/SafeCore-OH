-- ============================================================
-- SAFE CORE OCCUPATIONAL HEALTH — SETUP DATABASE LENGKAP (1x jalankan)
-- Supabase Dashboard > SQL Editor > New query > tempel semua > Run
-- ============================================================
-- SAFE CORE OCCUPATIONAL HEALTH — Skema Database Multi-Perusahaan (Supabase / PostgreSQL)
-- Jalankan di: Supabase Dashboard > SQL Editor

create extension if not exists pgcrypto;

create table public.companies (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,                 -- contoh: PT TBP
  name text not null,
  paramedic_emails text[] not null default '{}',
  created_at timestamptz not null default now()
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  company_id uuid references public.companies(id),
  role text not null check (role in ('super_admin','company_admin','paramedic','first_aider')),
  full_name text,
  created_at timestamptz not null default now()
);

-- Fungsi bantu (security definer agar tidak rekursif pada RLS)
create function public.my_company() returns uuid language sql stable security definer set search_path = public
as $$ select company_id from public.profiles where id = auth.uid() $$;
create function public.my_role() returns text language sql stable security definer set search_path = public
as $$ select role from public.profiles where id = auth.uid() $$;

-- Tabel record: data formulir disimpan fleksibel di kolom JSONB
do $$
declare t text;
begin
  foreach t in array array['usage_records','inspection_records','refill_records'] loop
    execute format($f$
      create table public.%I (
        company_id uuid not null references public.companies(id),
        id text not null,
        data jsonb not null,
        created_by uuid default auth.uid(),
        updated_at timestamptz not null default now(),
        primary key (company_id, id)
      )$f$, t);
    execute format('alter table public.%I enable row level security', t);
    execute format($f$create policy "baca perusahaan sendiri" on public.%I for select
      using (company_id = public.my_company() or public.my_role() = 'super_admin')$f$, t);
    execute format($f$create policy "tulis perusahaan sendiri" on public.%I for insert
      with check (company_id = public.my_company())$f$, t);
    execute format($f$create policy "ubah perusahaan sendiri" on public.%I for update
      using (company_id = public.my_company()) with check (company_id = public.my_company())$f$, t);
    execute format($f$create policy "hapus oleh admin" on public.%I for delete
      using (public.my_role() in ('company_admin','super_admin')
             and (company_id = public.my_company() or public.my_role() = 'super_admin'))$f$, t);
    execute format('create index on public.%I (company_id, updated_at desc)', t);
  end loop;
end $$;

-- updated_at otomatis
create function public.touch_updated_at() returns trigger language plpgsql as
$$ begin new.updated_at = now(); return new; end $$;
create trigger t1 before update on public.usage_records for each row execute function public.touch_updated_at();
create trigger t2 before update on public.inspection_records for each row execute function public.touch_updated_at();
create trigger t3 before update on public.refill_records for each row execute function public.touch_updated_at();

-- Hanya Paramedic/Admin yang boleh mengubah tanda tangan persetujuan inspeksi
create function public.guard_paramedic_approval() returns trigger language plpgsql as $$
begin
  if public.my_role() not in ('paramedic','company_admin','super_admin')
     and (new.data->'paramedicApproval') is distinct from (old.data->'paramedicApproval') then
    raise exception 'Hanya Paramedic atau Admin yang dapat mengubah persetujuan';
  end if;
  return new;
end $$;
create trigger guard_approval before update on public.inspection_records
  for each row execute function public.guard_paramedic_approval();

-- RLS companies & profiles
alter table public.companies enable row level security;
alter table public.profiles enable row level security;
create policy "lihat perusahaan sendiri" on public.companies for select
  using (id = public.my_company() or public.my_role() = 'super_admin');
create policy "lihat profil sendiri/sejawat" on public.profiles for select
  using (id = auth.uid() or company_id = public.my_company() or public.my_role() = 'super_admin');
-- Pembuatan/ubah akun dilakukan lewat Dashboard Supabase atau SQL (service role), bukan dari browser.

-- Data awal
insert into public.companies (code, name, paramedic_emails) values
 ('PT TBP','PT Trimegah Bangun Persada Tbk','{fatiquemanajementbp@gmail.com}'),
 ('PT GPS','PT. Gane Permai Sentosa','{}');

-- Menambah pengguna: 1) Authentication > Users > Add user (email+password)
-- 2) jalankan, ganti UUID & email:
-- insert into public.profiles (id, company_id, role, full_name)
-- values ('UUID-USER', (select id from public.companies where code='PT TBP'), 'paramedic', 'Nama Paramedic');

-- ===== Fase 3: master kotak =====
create table public.p3k_boxes (
  company_id uuid not null references public.companies(id),
  id text not null,
  data jsonb not null,
  created_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  primary key (company_id, id)
);
alter table public.p3k_boxes enable row level security;
create policy "baca perusahaan sendiri" on public.p3k_boxes for select
  using (company_id = public.my_company() or public.my_role() = 'super_admin');
-- hanya Admin yang mengelola master kotak
create policy "tambah oleh admin" on public.p3k_boxes for insert
  with check (company_id = public.my_company() and public.my_role() in ('company_admin','super_admin'));
create policy "ubah oleh admin" on public.p3k_boxes for update
  using (company_id = public.my_company() and public.my_role() in ('company_admin','super_admin'));
create policy "hapus oleh admin" on public.p3k_boxes for delete
  using (company_id = public.my_company() and public.my_role() in ('company_admin','super_admin'));
create trigger t4 before update on public.p3k_boxes for each row execute function public.touch_updated_at();

-- ===== Wellness Program =====
create table public.wellness_records (
  company_id uuid not null references public.companies(id),
  id text not null,
  data jsonb not null,
  created_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  primary key (company_id, id)
);
alter table public.wellness_records enable row level security;
create policy "baca perusahaan sendiri" on public.wellness_records for select
  using (company_id = public.my_company() or public.my_role() = 'super_admin');
create policy "tulis perusahaan sendiri" on public.wellness_records for insert
  with check (company_id = public.my_company());
create policy "ubah perusahaan sendiri" on public.wellness_records for update
  using (company_id = public.my_company()) with check (company_id = public.my_company());
create policy "hapus oleh admin" on public.wellness_records for delete
  using (company_id = public.my_company() and public.my_role() in ('company_admin','super_admin'));
create trigger t5 before update on public.wellness_records for each row execute function public.touch_updated_at();
create index on public.wellness_records (company_id, updated_at desc);

-- ===== Pendaftaran Wellness (tutup otomatis tgl 7) =====
create table public.wellness_registrations (
  company_id uuid not null references public.companies(id),
  id text not null,
  data jsonb not null,
  created_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  primary key (company_id, id)
);
alter table public.wellness_registrations enable row level security;
create policy "baca perusahaan sendiri" on public.wellness_registrations for select
  using (company_id = public.my_company() or public.my_role() = 'super_admin');
create policy "tulis perusahaan sendiri" on public.wellness_registrations for insert
  with check (company_id = public.my_company());
create policy "ubah perusahaan sendiri" on public.wellness_registrations for update
  using (company_id = public.my_company()) with check (company_id = public.my_company());
create policy "hapus oleh admin" on public.wellness_registrations for delete
  using (company_id = public.my_company() and public.my_role() in ('company_admin','super_admin'));
create trigger t6 before update on public.wellness_registrations for each row execute function public.touch_updated_at();

-- Penutupan otomatis di sisi server: peserta biasa hanya dapat mendaftar tanggal 1-7 (WIB)
-- untuk bulan berjalan. Admin perusahaan / super admin boleh mendaftarkan kapan saja.
create function public.guard_wellness_window() returns trigger language plpgsql as $$
declare tgl timestamp := (now() at time zone 'Asia/Jakarta');
begin
  if public.my_role() not in ('company_admin','super_admin') then
    if extract(day from tgl) > 7 then
      raise exception 'Pendaftaran Wellness Program ditutup (dibuka tanggal 1-7 setiap bulan)';
    end if;
    if (new.data->>'month') is distinct from to_char(tgl, 'YYYY-MM') then
      raise exception 'Pendaftaran hanya untuk bulan berjalan';
    end if;
  end if;
  return new;
end $$;
create trigger guard_window before insert on public.wellness_registrations
  for each row execute function public.guard_wellness_window();
create index on public.wellness_registrations (company_id, updated_at desc);

-- ===== LANGKAH TERAKHIR: jadikan akun pertama sebagai Super Admin =====
-- 1) Authentication > Users > Add user (isi email & password, centang Auto Confirm)
-- 2) Jalankan (ganti email Anda):
-- insert into public.profiles (id, company_id, role, full_name)
-- select id, (select id from public.companies where code='PT TBP'), 'super_admin', 'Admin Utama'
-- from auth.users where email = 'EMAIL_ANDA@contoh.com';
