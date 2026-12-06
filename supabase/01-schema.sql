-- =====================================================================
--  KAS PROYEK — skema database untuk Supabase
--  Jalankan SEKALI di Supabase: SQL Editor → New query → tempel → Run
-- =====================================================================

-- ---------- 1. Profil pengguna & peran --------------------------------
-- role: 'baru'      = baru daftar, belum diberi akses (menunggu admin)
--       'pelaksana' = hanya bisa mengajukan pengeluaran
--       'pengamat'  = hanya MELIHAT proyek tertentu yang dipilih admin (tabel akses_proyek)
--       'admin'     = akses penuh
create table public.profiles (
  id      uuid primary key references auth.users(id) on delete cascade,
  nama    text not null default '',
  email   text,
  role    text not null default 'baru' check (role in ('baru','pelaksana','pengamat','admin')),
  dibuat  timestamptz not null default now()
);

create or replace function public.peran() returns text
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid()
$$;
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.peran() = 'admin', false)
$$;
create or replace function public.is_aktif() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.peran() in ('admin','pelaksana'), false)
$$;

-- Profil dibuat otomatis saat orang mendaftar.
-- Pendaftar PERTAMA otomatis menjadi admin; berikutnya berstatus 'baru'.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, nama, email, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nama', ''),
    new.email,
    case when exists (select 1 from public.profiles where role = 'admin') then 'baru' else 'admin' end
  );
  return new;
end $$;
create trigger on_auth_user_created
  after insert on auth.users for each row execute function public.handle_new_user();

-- Hanya admin yang boleh mengubah peran, dan harus selalu ada minimal 1 admin.
create or replace function public.jaga_peran() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.role is distinct from old.role then
    -- auth.uid() kosong = dijalankan dari SQL Editor / server (boleh)
    if auth.uid() is not null and not public.is_admin() then
      raise exception 'Hanya admin yang boleh mengubah peran';
    end if;
    if old.role = 'admin' and new.role <> 'admin'
       and not exists (select 1 from public.profiles where role = 'admin' and id <> old.id) then
      raise exception 'Minimal harus ada satu admin';
    end if;
  end if;
  new.id := old.id; new.email := old.email; new.dibuat := old.dibuat;
  return new;
end $$;
create trigger profiles_jaga_peran before update on public.profiles
  for each row execute function public.jaga_peran();

alter table public.profiles enable row level security;
create policy profiles_baca on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_admin());
create policy profiles_ubah on public.profiles for update to authenticated
  using (id = auth.uid() or public.is_admin()) with check (id = auth.uid() or public.is_admin());
create policy profiles_hapus on public.profiles for delete to authenticated
  using (public.is_admin() and id <> auth.uid());

-- ---------- 2. Proyek -------------------------------------------------
create table public.proyek (
  id          uuid primary key default gen_random_uuid(),
  nama        text not null,
  klien       text not null default '',
  lokasi      text not null default '',
  nokontrak   text not null default '',
  tglkontrak  date,
  jenis       text not null default '',
  nilai       bigint not null default 0,
  mulai       date,
  selesai     date,
  durasi      integer not null default 0,
  status      text not null default 'Berjalan',
  warna       text not null default '#ffc20e',
  catatan     text not null default '',
  dibuat      timestamptz not null default now()
);
alter table public.proyek enable row level security;
create policy proyek_admin on public.proyek for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- Pelaksana hanya melihat nama/warna/status proyek, bukan nilai kontrak.
create view public.daftar_proyek as
  select id, nama, warna, status from public.proyek where public.is_aktif();
revoke all on public.daftar_proyek from anon;
grant select on public.daftar_proyek to authenticated;

-- Pengamat: proyek mana saja yang boleh dilihat (diatur admin)
create table public.akses_proyek (
  user_id   uuid not null references public.profiles(id) on delete cascade,
  proyek_id uuid not null references public.proyek(id) on delete cascade,
  dibuat    timestamptz not null default now(),
  primary key (user_id, proyek_id)
);
alter table public.akses_proyek enable row level security;
create policy akses_admin on public.akses_proyek for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
create policy akses_sendiri on public.akses_proyek for select to authenticated
  using (user_id = auth.uid());

create or replace function public.boleh_lihat_proyek(pid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.peran() = 'pengamat', false)
     and exists (select 1 from public.akses_proyek where user_id = auth.uid() and proyek_id = pid)
$$;
create policy proyek_pengamat on public.proyek for select to authenticated
  using (public.boleh_lihat_proyek(id));

-- ---------- 3. Transaksi ----------------------------------------------
-- status: 'disetujui' = masuk buku kas
--         'menunggu'  = ajuan pelaksana, belum diperiksa admin
--         'ditolak'   = ajuan ditolak (alasan diisi admin)
create table public.transaksi (
  id          uuid primary key default gen_random_uuid(),
  proyek_id   uuid not null references public.proyek(id) on delete cascade,
  tgl         date not null,
  jenis       text not null check (jenis in ('in','out')),
  kat         text not null default '',
  ket         text not null,
  pihak       text not null default '',
  jml         bigint not null check (jml > 0),
  hutang      boolean not null default false,
  lunas_tgl   date,
  nota        jsonb not null default '[]'::jsonb,
  status      text not null default 'disetujui' check (status in ('menunggu','disetujui','ditolak')),
  alasan      text,
  diproses    timestamptz,
  diproses_oleh uuid references public.profiles(id) on delete set null,  -- admin yang menyetujui/menolak
  dibuat_oleh uuid default auth.uid() references public.profiles(id) on delete set null,  -- yang menginput
  dibuat      timestamptz not null default now(),
  diubah      timestamptz,
  diubah_oleh uuid references public.profiles(id) on delete set null    -- terakhir diubah oleh
);
create index transaksi_proyek_idx on public.transaksi (proyek_id);
create index transaksi_oleh_idx   on public.transaksi (dibuat_oleh);

-- Jejak otomatis: siapa menginput, siapa menyetujui/menolak, siapa terakhir mengubah.
-- Diisi oleh database (tidak bisa dipalsukan dari aplikasi).
create or replace function public.jejak_transaksi() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if auth.uid() is not null then
      new.dibuat_oleh := auth.uid();
      new.dibuat := now();
      new.diubah := null; new.diubah_oleh := null;
      if new.status = 'menunggu' then new.diproses := null; new.diproses_oleh := null; end if;
    end if;
    return new;
  end if;
  new.dibuat_oleh := old.dibuat_oleh;
  new.dibuat := old.dibuat;
  if new.status is distinct from old.status then
    new.diproses := now(); new.diproses_oleh := auth.uid();
    new.diubah := old.diubah; new.diubah_oleh := old.diubah_oleh;
  else
    new.diproses := old.diproses; new.diproses_oleh := old.diproses_oleh;
    new.diubah := now(); new.diubah_oleh := auth.uid();
  end if;
  return new;
end $$;
create trigger transaksi_jejak before insert or update on public.transaksi
  for each row execute function public.jejak_transaksi();

alter table public.transaksi enable row level security;
-- Admin: akses penuh
create policy transaksi_admin on public.transaksi for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
-- Pelaksana: hanya melihat ajuannya sendiri
create policy transaksi_pel_baca on public.transaksi for select to authenticated
  using (public.peran() = 'pelaksana' and dibuat_oleh = auth.uid());
-- Pelaksana: hanya boleh MENAMBAH pengeluaran berstatus 'menunggu'
create policy transaksi_pel_tambah on public.transaksi for insert to authenticated
  with check (public.peran() = 'pelaksana' and dibuat_oleh = auth.uid()
              and jenis = 'out' and status = 'menunggu' and alasan is null and diproses is null);
-- Pelaksana: boleh membatalkan ajuannya sendiri selama belum diproses
create policy transaksi_pel_batal on public.transaksi for delete to authenticated
  using (public.peran() = 'pelaksana' and dibuat_oleh = auth.uid() and status = 'menunggu');
-- (Tidak ada izin UPDATE untuk pelaksana: data yang sudah masuk tidak bisa diubah.)
-- Pengamat: hanya MELIHAT transaksi yang sudah disetujui di proyek yang dibagikan kepadanya
create policy transaksi_pengamat on public.transaksi for select to authenticated
  using (status = 'disetujui' and public.boleh_lihat_proyek(proyek_id));

-- Nama pengguna untuk keterangan "diinput oleh" (tanpa email/peran)
create or replace function public.nama_pengguna() returns table (id uuid, nama text)
language sql stable security definer set search_path = public as $$
  select p.id, coalesce(nullif(p.nama, ''), split_part(p.email, '@', 1))
  from public.profiles p
  where public.peran() in ('admin', 'pelaksana', 'pengamat')
$$;
revoke execute on function public.nama_pengguna() from public, anon;
grant execute on function public.nama_pengguna() to authenticated;

-- Pengamat boleh membuka foto yang menempel pada transaksi di proyeknya
create or replace function public.boleh_lihat_file(path text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.peran() = 'pengamat', false) and exists (
    select 1 from public.transaksi t
    join public.akses_proyek a on a.proyek_id = t.proyek_id and a.user_id = auth.uid()
    where t.status = 'disetujui' and t.nota @> jsonb_build_array(jsonb_build_object('id', path))
  )
$$;

-- ---------- 4. Penyimpanan foto nota & barang --------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('nota', 'nota', false, 10485760, array['image/jpeg','image/png','image/webp','image/gif','application/pdf'])
on conflict (id) do nothing;

-- File disimpan di folder <id pengguna>/...
create policy nota_unggah on storage.objects for insert to authenticated
  with check (bucket_id = 'nota' and public.is_aktif() and (storage.foldername(name))[1] = auth.uid()::text);
create policy nota_lihat on storage.objects for select to authenticated
  using (bucket_id = 'nota' and (public.is_admin() or (storage.foldername(name))[1] = auth.uid()::text
                                  or public.boleh_lihat_file(name)));
create policy nota_hapus on storage.objects for delete to authenticated
  using (bucket_id = 'nota' and (public.is_admin() or (storage.foldername(name))[1] = auth.uid()::text));

-- ---------- 5. Ping untuk menjaga project tetap aktif -----------------
-- Dipanggil GitHub Actions tiap 3 hari (lihat .github/workflows). Tidak membuka data apa pun.
create or replace function public.ping() returns text
language sql stable as $$ select 'ok'::text $$;
grant execute on function public.ping() to anon, authenticated;
