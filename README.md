# Safe Core Occupational Health

Aplikasi web pengelolaan kotak P3K dan program kesehatan kerja: penggunaan, inspeksi, isi ulang,
Wellness Program Report, dan dashboard rekap. Mendukung banyak perusahaan (multi-tenant).

> Repositori **privat**. Jangan menaruh kunci rahasia (service_role key, API key Resend) di sini.

## Fitur
- Lembar penggunaan P3K, checklist inspeksi, permintaan isi ulang (tanda tangan digital, cetak formulir resmi)
- Wellness Report: total jarak per No Induk Karyawan, pemenang per kategori usia dan jenis kelamin
- Dashboard: KPI, pengingat jadwal inspeksi, grafik tren 6 bulan, master kotak P3K dan QR code
- Mode lokal (data di browser) atau mode cloud (Supabase, login berperan)
- PWA: dapat dipasang di HP dan dibuka offline

## Struktur
| Berkas | Fungsi |
|---|---|
| `index.html` | Aplikasi lengkap (satu file) |
| `sw.js`, `manifest.webmanifest`, `icon.svg` | PWA |
| `supabase/setup_lengkap.sql` | Struktur database lengkap (jalankan sekali) |
| `supabase/tambahan_wellness.sql`, `tambahan_pendaftaran_wellness.sql` | Tabel Wellness untuk database yang sudah ada |
| `supabase/notify-paramedic/index.ts` | Fungsi email notifikasi (opsional) |
| `docs/PANDUAN_SIAP_PAKAI.md` | Panduan aktivasi cloud dan hosting |

## Menjalankan lokal
Buka `index.html` di Chrome atau Edge. Mode lokal langsung berfungsi tanpa server.
Tombol **Muat Data Contoh** di Dashboard mengisi data uji.

## Mengaktifkan cloud
Ikuti `docs/PANDUAN_SIAP_PAKAI.md`: buat proyek Supabase, jalankan `supabase/setup_lengkap.sql`,
lalu isi Project URL dan anon key di panel pengaturan pada bagian bawah web.

## Hosting
- Netlify, Vercel, atau Cloudflare Pages dapat dihubungkan ke repositori privat ini (gratis).
- GitHub Pages untuk repositori privat memerlukan paket GitHub berbayar.

## Catatan keamanan
- Ganti password dashboard bawaan segera setelah pertama kali masuk (mode lokal).
- Proteksi mode lokal hanya penghalang sederhana. Gunakan mode cloud untuk data perusahaan.
- Anon key Supabase boleh ada di klien; service_role key tidak boleh.

## Riwayat versi
- 1.7.0 Wellness Program: pendaftaran peserta (tutup otomatis tgl 7), pemenang bulanan
- 1.6.0 Wellness Report dan rekap pemenang
- 1.5.x Tampilan baru, perbaikan login dashboard
- 1.4.0 Pengaturan Supabase dari dalam web
- 1.3.0 Master kotak, QR, pengingat, grafik, PWA
- 1.2.0 Layer cloud (login berperan, sinkronisasi)
- 1.1.0 Branding Safe Core, konfigurasi terpusat
