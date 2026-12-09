# Kas Proyek — catatan keuangan multi-proyek

Aplikasi web untuk mencatat dana masuk dan pengeluaran tiap proyek konstruksi, dengan login, peran **Admin**, **Pelaksana**, dan **Pengamat** (lihat saja per proyek), nama penginput di setiap transaksi, foto nota/barang, rekap mingguan, hutang toko, unduh Excel, dan bisa **diinstal di HP**.

Aplikasinya berupa file statis (HTML + JavaScript). Database, login, dan penyimpanan foto memakai **Supabase**, jadi file ini bisa dipasang di **GitHub Pages**, **Netlify/Vercel**, atau **hosting sendiri (cPanel)** tanpa PHP atau MySQL.

---

## Isi paket

| File | Fungsi |
|---|---|
| `index.html` | Aplikasinya |
| `config.js` | Alamat database (wajib diisi, langkah 3) |
| `lib/supabase.js` | Pustaka koneksi Supabase |
| `lib/exceljs.min.js` | Pustaka pembuat file Excel (berwarna) |
| `manifest.webmanifest`, `sw.js`, `icons/` | Supaya bisa diinstal di HP seperti aplikasi |
| `.github/workflows/supabase-keepalive.yml` | Tugas otomatis GitHub yang menjaga Supabase tetap aktif |
| `supabase/01-schema.sql` | Struktur database + aturan akses (wajib) |
| `supabase/04-izin-akses.sql` | Memasang izin akses tabel bila muncul *permission denied* |
| `supabase/03-update-ke-terbaru.sql` | **Pembaruan** untuk database yang sudah pernah dipasang (lihat bawah) |
| `supabase/02-data-awal.sql` | Data proyek Rumah 2 Lantai Bu Nova & SMKN 3 Jombang (opsional) |

---

## Langkah 1 — Buat database di Supabase (± 5 menit)

1. Daftar/masuk di **https://supabase.com** → **New project**.
2. Isi nama (mis. `kas-proyek`), buat **Database Password** (simpan baik-baik), pilih **Region: Southeast Asia (Singapore)** supaya cepat dari Indonesia.
3. Tunggu sampai project siap.
4. Buka menu **SQL Editor** → **New query** → salin seluruh isi `supabase/01-schema.sql` → **Run**. Harus muncul "Success".
5. (Opsional) Ulangi dengan isi `supabase/02-data-awal.sql` untuk memindahkan data proyek yang sudah ada: Rumah 2 Lantai Bu Nova (72 transaksi) dan SMKN 3 Jombang (121 transaksi), data s.d. 5 Desember 2026.

> **Sudah pernah menjalankan 01/02 sebelumnya?** Jangan jalankan ulang (akan muncul error *duplicate key*).
> Jalankan **`supabase/03-update-ke-terbaru.sql`** saja. File ini melengkapi struktur database ke versi terbaru
> dan mengganti data hasil impor dengan data terbaru, **tanpa menghapus transaksi yang diinput lewat aplikasi**.
> Aman dijalankan lebih dari sekali. Pesan *NOTICE … does not exist, skipping* itu normal.

## Langkah 2 — Atur login

Buka **Authentication**:

1. **Sign In / Providers → Email**: pastikan aktif.
   **Matikan "Confirm email"** untuk tahap awal. Server email bawaan Supabase hanya mengirim ke anggota tim project Supabase dengan batas sangat kecil, sehingga email konfirmasi tidak akan sampai ke pelaksana. Keamanan tetap terjaga karena setiap akun baru harus **diaktifkan admin** dulu.
2. **URL Configuration**:
   - **Site URL**: alamat aplikasi Anda, mis. `https://namaanda.github.io/kas-proyek/`
   - **Redirect URLs**: tambahkan alamat yang sama (dan alamat hosting sendiri kalau nanti dipindah).
3. (Disarankan, untuk fitur **Lupa kata sandi**) **Emails → SMTP Settings** → aktifkan *Custom SMTP* memakai layanan email gratis seperti **Brevo** atau Gmail (App Password). Tanpa ini, email atur-ulang kata sandi tidak terkirim; admin masih bisa mereset kata sandi pengguna dari menu **Authentication → Users**.

## Langkah 3 — Isi `config.js`

Di Supabase klik tombol **Connect** (atas dashboard) → bagian **Framework** → lihat kotak `.env.local` di langkah 3 (abaikan langkah *Install packages* dan *shadcn*). Salin:

- nilai `NEXT_PUBLIC_SUPABASE_URL` → `SUPABASE_URL`
- nilai `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` (diawali `sb_publishable_`) → `SUPABASE_ANON_KEY`

Publishable key juga ada di **Project Settings → API Keys**. Kunci `anon` lama (tab *Legacy API Keys*) juga masih bisa dipakai.

```js
window.KAS_CONFIG = {
  SUPABASE_URL: 'https://abcdefgh.supabase.co',
  SUPABASE_ANON_KEY: 'sb_publishable_xxxxxxxx',
  NAMA_APLIKASI: 'Kas Proyek CV Anda'
};
```

> Kunci **anon/publishable** memang aman dipasang di file publik; data dilindungi aturan akses di database.
> **Jangan pernah** memasang kunci **secret** (`sb_secret_…`) atau **service_role**.

## Langkah 4a — Online lewat GitHub Pages (gratis)

1. Buat akun di **https://github.com** → **New repository**, mis. `kas-proyek`, pilih **Public**.
2. **Add file → Upload files** → seret semua isi folder ini (`index.html`, `config.js`, `manifest.webmanifest`, `sw.js`, folder `lib` dan `icons`, boleh juga `supabase` dan `README.md`) → **Commit changes**.
   Folder `.github` sering tidak ikut terunggah karena namanya diawali titik. Kalau tidak muncul di repository, buat manual: **Add file → Create new file** → ketik nama `.github/workflows/supabase-keepalive.yml` → tempel isi file tersebut → **Commit**.
3. **Settings → Pages** → *Source: Deploy from a branch* → *Branch: `main`* / *folder `/ (root)`* → **Save**.
4. Tunggu 1–2 menit. Alamat aplikasi: `https://NAMA-AKUN.github.io/kas-proyek/`
5. Masukkan alamat ini ke **Site URL** dan **Redirect URLs** di Supabase (Langkah 2).

> GitHub Pages gratis mensyaratkan repository **Public**, artinya kode dan `config.js` bisa dilihat orang. Itu aman karena tanpa akun yang diaktifkan admin, data tidak bisa dibaca. Kalau ingin kodenya tertutup, gunakan hosting sendiri atau Netlify/Vercel.

## Langkah 4b — Online di hosting sendiri (cPanel)

1. Buka **File Manager** → masuk ke `public_html` (atau buat subfolder, mis. `public_html/kas`).
2. Upload `index.html`, `config.js`, `manifest.webmanifest`, `sw.js`, folder `lib` dan `icons` (boleh dalam bentuk ZIP lalu **Extract**).
3. Pastikan domain memakai **HTTPS** (aktifkan SSL/AutoSSL di cPanel).
4. Alamatnya mis. `https://kas.perusahaananda.co.id/` → masukkan ke **Site URL / Redirect URLs** Supabase.

Tidak perlu PHP, MySQL, atau pengaturan server lain.

## Langkah 5 — Akun admin pertama

**Segera setelah aplikasi online**, buka alamatnya → **Daftar** → isi nama, email, kata sandi.
**Pendaftar pertama otomatis menjadi Admin.** Pendaftar berikutnya berstatus *Belum aktif*.

## Langkah 6 — Menambah pengguna

Ada dua cara:

**a. Admin membuatkan akun (disarankan untuk pengamat/klien)**
1. Menu **Pengguna** → **+ Buat akun**.
2. Isi nama, email, kata sandi (sudah dibuatkan acak, bisa diganti), pilih peran. Untuk **Pengamat**, centang proyek yang boleh dilihat.
3. Tekan **Buat akun** → **Salin info login** → kirim ke orangnya (mis. lewat WhatsApp). Kata sandi hanya tampil sekali.

> Cara ini memerlukan **"Confirm email" dimatikan** (Langkah 2). Admin tetap masuk dengan akunnya sendiri selama proses ini.

**b. Orangnya mendaftar sendiri**
1. Kirim alamat aplikasi → mereka menekan **Daftar**.
2. Admin membuka **Pengguna** (ada angka kuning bila ada pendaftar baru) → pilih perannya.

**Peran yang tersedia:**
- **Pengamat (lihat saja)**: hanya melihat proyek yang dicentang admin, yaitu buku kas, rekap, hutang, foto, dan unduh Excel. Tidak bisa mengubah, menambah, atau melihat proyek lain dan ajuan yang belum disetujui. Cocok untuk pemilik proyek, klien, atau atasan. Atur proyeknya lewat tombol **Atur proyek** di tabel Pengguna; di halaman proyek admin juga terlihat “Dibagikan ke: …”.
- **Pelaksana**: hanya bisa *mengajukan* pengeluaran + foto nota/barang. Tidak bisa melihat buku kas, saldo, dana masuk, atau nilai kontrak, dan tidak bisa mengubah data apa pun.
- **Admin**: akses penuh.
- **Belum aktif**: tidak punya akses (dipakai juga untuk mencabut akses).

Mengganti kata sandi pengguna lain: Supabase → **Authentication → Users** → pilih pengguna → *Send password recovery* (perlu SMTP) atau hapus lalu buat ulang akunnya.

## Cara kerja ajuan pelaksana

1. Pelaksana memilih proyek → isi pengeluaran + foto → **Kirim ajuan**.
2. Admin melihat angka kuning di tab proyek → tab **Ajuan pelaksana** → **Setujui** (masuk buku kas) atau **Tolak** (dengan alasan).
3. Pelaksana melihat statusnya: Menunggu / Disetujui / Ditolak. Ajuan yang masih menunggu bisa dibatalkan sendiri; setelah diproses, hanya admin yang bisa mengubahnya.

Aturan ini dijaga **di database** (Row Level Security), bukan hanya di tampilan, sehingga tetap aman walaupun seseorang mengutak-atik browsernya.

## Latar halaman login

Bawaannya berupa ilustrasi konstruksi (cetak biru, gedung, tower crane). Untuk memakai foto sendiri (mis. foto proyek):

1. Di GitHub: **Add file → Upload files** → unggah foto (JPG, lebar ±1600 px, ukuran < 500 KB), mis. ke folder `img/latar.jpg`.
2. Edit `config.js` → tambahkan baris `LATAR_LOGIN: 'img/latar.jpg',` di dalam `window.KAS_CONFIG = { ... }` → **Commit**.

Foto otomatis diberi lapisan gelap supaya kotak login tetap terbaca. Kosongkan (`''`) untuk kembali ke latar bawaan.

## Siapa yang menginput

Setiap transaksi di buku kas menampilkan jejaknya, misalnya:

- *Diinput Bayu* (dicatat langsung oleh admin)
- *Diajukan Darto · disetujui Bayu 30 Nov 2026* (ajuan pelaksana)
- *… · diubah Bayu 2 Des 2026* (bila diubah setelahnya)
- *Data awal (impor)* (data yang dipindahkan dari Excel)

Nama ini diisi otomatis oleh database dari akun yang sedang login, sehingga tidak bisa dipalsukan. Kotak pencarian juga bisa dipakai untuk mencari nama penginput, dan file Excel memuat kolom *Diinput oleh*, *Disetujui oleh*, dan *Terakhir diubah oleh*.

## Instal di HP

Setelah aplikasi online (harus **HTTPS**, GitHub Pages sudah otomatis):

- **Android (Chrome)**: buka alamat aplikasi → tekan tombol **Instal aplikasi** di bagian atas (atau menu ⋮ → *Instal aplikasi*).
- **iPhone/iPad (Safari)**: tekan **Instal aplikasi** untuk melihat petunjuk, atau **Bagikan** → **Tambahkan ke Layar Utama**.

Aplikasi terbuka layar penuh dengan ikon Kas Proyek. Saat sinyal hilang, tampilan tetap terbuka, tetapi **menyimpan data tetap memerlukan internet**.

> Mengganti nama di layar HP: ubah `"name"` dan `"short_name"` di `manifest.webmanifest`.
> Setelah mengubah `index.html`, naikkan versi di baris `const VERSI = 'kas-proyek-v1'` pada `sw.js` (mis. `v2`) agar HP mengambil versi terbaru.

## Menjaga Supabase tetap aktif (otomatis)

File `.github/workflows/supabase-keepalive.yml` membuat GitHub "menyapa" database **tiap 3 hari** sehingga project gratis tidak di-pause walaupun aplikasi jarang dibuka. Tidak ada data yang dibaca atau diubah. Alamat dan kunci diambil dari `config.js`, jadi tidak perlu pengaturan tambahan.

- Cek berjalan atau tidak: tab **Actions** di repository → *Jaga Supabase tetap aktif*. Bisa juga dijalankan manual dengan **Run workflow**.
- Tanda silang merah artinya database tidak menjawab (kemungkinan sedang paused) → buka dashboard Supabase → **Resume project**.
- GitHub menonaktifkan jadwal otomatis bila repository tidak ada aktivitas sekitar 60 hari. Bila mendapat email pemberitahuan dari GitHub, cukup buka tab **Actions** dan aktifkan lagi.

---

## Batas paket gratis Supabase (dicek November 2026)

- Database 500 MB per project. Cukup untuk ratusan ribu transaksi.
- Penyimpanan file 1 GB. Foto otomatis dikecilkan (±100–300 KB), jadi muat ribuan foto.
- **Project gratis dihentikan sementara (pause) bila tidak dipakai sekitar 1 minggu.** Tugas otomatis GitHub di atas mencegah hal ini. Kalau tetap terjadi, data tidak hilang: buka dashboard Supabase → pilih project → **Resume project**. Supabase juga mengirim email peringatan sekitar seminggu sebelumnya. Paket Pro (berbayar) tidak pernah di-pause dan mendapat backup otomatis.
- Paket gratis **tidak punya backup otomatis**. Unduh **Download semua (Excel)** secara berkala sebagai cadangan.

## Pemecahan masalah

| Gejala | Penyebab & solusi |
|---|---|
| Muncul "Belum terhubung ke database" | `config.js` belum diisi atau salah ketik. |
| "Email belum dikonfirmasi" saat masuk | Matikan *Confirm email* (Langkah 2), atau konfirmasi pengguna dari **Authentication → Users**. |
| Pengguna terdaftar tapi "Menunggu aktivasi" | Admin belum memberi peran di menu **Pengguna**. |
| Email lupa kata sandi tidak datang | Pasang Custom SMTP (Langkah 2.3), atau admin mereset dari **Authentication → Users**. |
| Aplikasi tidak bisa dibuka sama sekali / data tidak muncul | Cek apakah project Supabase sedang *paused*, lalu **Resume project** di dashboard. |
| "permission denied for table …" saat daftar/masuk | Jalankan `supabase/04-izin-akses.sql` di SQL Editor (project Supabase baru tidak memberi izin tabel otomatis). |
| Tidak bisa menjadikan diri sendiri bukan admin | Disengaja: minimal harus ada satu admin. |

## Mengganti admin pertama secara manual (darurat)

Di Supabase **SQL Editor**:

```sql
update public.profiles set role = 'admin' where email = 'email@anda.com';
```
