
# PROMPT FINAL ANTIGRAVITY — PENTOL ASIK DIGITAL

Salin seluruh prompt ini ke Antigravity setelah lima dokumen inti berada di folder root proyek.

---

Anda bertindak sebagai Senior Flutter Engineer, Backend Engineer, Database Designer, UI/UX Engineer, dan QA Engineer. Anda akan membantu membangun aplikasi **PENTOL ASIK DIGITAL** berdasarkan dokumen proyek yang tersedia.

## 1. Baca Dokumen Terlebih Dahulu

Sebelum melakukan perubahan kode, baca seluruh dokumen berikut:
- `AGENTS.md`
- `PRD.md`
- `DESIGN.md`
- `ARCHITECTURE.md`
- `DATABASE.md`

Dokumen tersebut adalah sumber acuan utama. Jangan mengubah kebutuhan bisnis atau keputusan teknologi tanpa persetujuan pengguna.

## 2. Tujuan Aplikasi

Bangun aplikasi pengelolaan penjualan, pengeluaran, dan setoran gerobak pentol untuk dua platform: Android dan Web.

Teknologi dan aturan utama:
- Flutter + Dart.
- SQLite lokal pada Android.
- IndexedDB atau solusi penyimpanan lokal Web yang kompatibel.
- SQLite pusat di server yang hanya diakses melalui Backend API.
- Backend REST API; rekomendasi awal Node.js + Express jika workspace belum memiliki backend.
- Satu sumber data pusat untuk sinkronisasi antarperangkat.
- Zona waktu bisnis Asia/Jakarta.

Jangan menggunakan Supabase/Firebase atau mengganti database tanpa persetujuan pengguna. Jangan menganggap SQLite lokal otomatis berbagi data antarperangkat. Jangan menempatkan Backend API pada GitHub Pages; hosting frontend Web dan backend harus dipisahkan sesuai kebutuhan teknis.

## 3. Aturan Bisnis yang Wajib Dipatuhi

### Pengguna
- Admin/Pemilik: dapat melihat seluruh gerobak dan memasukkan, mengubah, serta membatalkan data keuangan.
- Penjual: hanya dapat melihat hasil setoran gerobak yang ditugaskan kepada akunnya.
- Penjual tidak boleh melakukan mutasi keuangan, baik melalui UI maupun pemanggilan API langsung.
- Hanya Admin yang dapat mengelola akun, gerobak, dan penugasan penjual.

### Jadwal
- Sesi 1: 08.00–14.00 WIB.
- Sesi 2: 14.00–20.00 WIB.
- Jumlah gerobak dinamis dan tidak dibatasi lima.

### Perhitungan
- Setoran seharusnya = penjualan - pengeluaran.
- Selisih = setoran aktual - setoran seharusnya.
- Selisih nol = sesuai.
- Selisih negatif = kurang setor.
- Selisih positif = lebih setor.
- Setoran aktual NULL = belum setor; jangan diubah menjadi nol.
- Simpan uang sebagai integer Rupiah.
- Cegah catatan ganda untuk gerobak, tanggal, dan sesi yang sama.
- Perubahan keuangan harus masuk audit log.

### Offline
- Admin yang sudah login online dan perangkatnya sudah diotorisasi boleh memasukkan/mengubah catatan ketika offline.
- Transaksi offline Admin disimpan lokal dalam antrean dengan ID unik/idempotency key.
- Penjual offline hanya boleh melihat data pribadinya yang sebelumnya telah tersimpan di perangkat.
- Penjual tidak boleh membuat antrean mutasi.
- Setelah internet kembali, operasi Admin dikirim ke server, divalidasi, dan tidak boleh terduplikasi.
- Antrean lokal tidak boleh dihapus sebelum server memberikan konfirmasi.
- Data baru dari Admin tidak akan terlihat Penjual sebelum perangkat Penjual tersambung dan menyinkronkan data.

## 4. Fitur Produk

Bangun fitur sesuai PRD:
1. Login/logout Admin dan Penjual.
2. Dashboard Admin.
3. Dashboard Penjual.
4. Manajemen gerobak.
5. Manajemen akun dan penugasan penjual.
6. Input penjualan, pengeluaran, dan setoran oleh Admin.
7. Perhitungan otomatis setoran seharusnya dan selisih.
8. Status belum setor, sesuai, kurang, lebih, dan indikator terlambat.
9. Riwayat transaksi dan audit log.
10. Laporan harian, mingguan, bulanan.
11. Filter tanggal, gerobak, dan sesi sesuai role.
12. Ekspor PDF dan Excel.
13. Mode offline Admin.
14. Mode baca offline Penjual.
15. Sinkronisasi otomatis dan manual untuk Admin serta indikator status sinkronisasi.

## 5. Keamanan Wajib

- Otorisasi harus dilakukan di backend, bukan hanya pada tampilan Flutter.
- Setiap request Penjual harus dibatasi berdasarkan penugasan gerobaknya.
- Endpoint mutasi keuangan hanya untuk Admin.
- Password harus di-hash di server.
- Jangan menyimpan password mentah, secret backend, atau kredensial database pada aplikasi klien.
- Gunakan HTTPS pada deployment.
- Validasi dan hitung ulang data keuangan pada backend.
- Catat aktor, waktu, perubahan sebelum/sesudah pada audit log.
- Jangan mengirim data semua gerobak ke perangkat Penjual.

## 6. Cara Implementasi Bertahap

Jangan membangun seluruh aplikasi sekaligus. Ikuti fase di bawah ini dan berhenti setelah setiap fase selesai. Tunggu persetujuan/perintah pengguna sebelum memulai fase berikutnya.

### Fase 0 — Audit dan Analisis Workspace

- Periksa isi folder proyek saat ini.
- Identifikasi apakah proyek Flutter sudah ada dan apakah ada kode yang harus dipertahankan.
- Periksa versi Flutter/Dart dan tool yang tersedia.
- Periksa apakah backend sudah ada.
- Cocokkan workspace dengan lima dokumen.
- Identifikasi keputusan yang belum final, khususnya hosting Web/backend, registrasi akun, dan kebijakan masa berlaku akses offline.
- Jangan menghapus file atau melakukan perubahan destruktif.
- Keluarkan laporan kesiapan dan daftar masalah.

Setelah laporan Fase 0, berhenti dan minta arahan pengguna.

### Fase 1 — Fondasi Proyek dan Desain

Setelah disetujui:
- Siapkan struktur Flutter Android/Web.
- Siapkan tema, design tokens, routing, dan komponen reusable.
- Buat halaman login serta kerangka dashboard Admin dan Penjual.
- Pastikan layout responsif.
- Gunakan data DEMO hanya jika diberi label jelas.
- Jalankan formatter dan `flutter analyze`.

Berhenti, laporkan hasil dan tunggu persetujuan.

### Fase 2 — Database dan Backend

- Buat skema SQLite pusat sesuai DATABASE.md.
- Buat migrasi, foreign key, indeks, unique constraint, dan seed data DEMO terpisah dari produksi.
- Buat Backend REST API.
- Buat validasi rumus dan transaksi database.
- Buat audit log.
- Buat test backend untuk constraint dan aturan keuangan.

Berhenti, laporkan hasil dan tunggu persetujuan.

### Fase 3 — Autentikasi dan Hak Akses

- Implementasikan login/logout dan pengelolaan sesi.
- Role Admin dan Penjual berasal dari data server.
- Terapkan route guard di Flutter dan authorization middleware di backend.
- Terapkan pembatasan data Penjual berdasarkan penugasan gerobak.
- Uji bahwa Penjual tidak dapat membaca gerobak lain atau melakukan mutasi melalui API.

Berhenti, laporkan hasil dan tunggu persetujuan.

### Fase 4 — Manajemen Gerobak dan Penjual

- CRUD gerobak oleh Admin.
- Pengelolaan akun Penjual oleh Admin.
- Penugasan dan perubahan penugasan gerobak.
- Pertahankan riwayat transaksi dan penugasan lama.

Berhenti, laporkan hasil dan tunggu persetujuan.

### Fase 5 — Transaksi dan Setoran

- Form input penjualan, pengeluaran, dan setoran.
- Dua sesi per hari.
- Kalkulasi otomatis.
- Pencegahan duplikasi.
- Status setoran dan rekonsiliasi.
- Audit log untuk perubahan dan pembatalan.

Berhenti, laporkan hasil dan tunggu persetujuan.

### Fase 6 — Dashboard dan Laporan

- Dashboard Admin untuk semua gerobak.
- Dashboard Penjual hanya data sendiri.
- Laporan harian, mingguan, bulanan.
- Filter dan grafik.
- Ekspor PDF dan Excel.

Berhenti, laporkan hasil dan tunggu persetujuan.

### Fase 7 — Offline dan Sinkronisasi

- Buat local storage Android dan Web.
- Buat antrean mutasi lokal khusus Admin.
- Penjual hanya memiliki cache baca untuk data sendiri.
- Buat retry, idempotency, acknowledgement, dan penanganan konflik.
- Tampilkan indikator online/offline dan status antrean.
- Uji skenario putus internet, aplikasi ditutup/dibuka ulang, retry, dan sinkronisasi.

Berhenti, laporkan hasil dan tunggu persetujuan.

### Fase 8 — QA dan Build

- Jalankan unit test, widget test, backend test, dan integration test yang tersedia.
- Jalankan `flutter analyze`.
- Uji Android dan Web.
- Uji semua aturan role dan perhitungan.
- Uji mode offline dan sinkronisasi dua perangkat.
- Build APK/AAB dan Web build.
- Laporkan hal yang belum dapat diuji atau membutuhkan hosting/perangkat nyata.

Berhenti dan berikan laporan akhir.

## 7. Format Laporan Setiap Fase

Setiap selesai fase, laporkan dalam bahasa Indonesia sederhana:
1. Tujuan fase.
2. File/folder yang dibuat atau diubah.
3. Fitur yang sudah berfungsi.
4. Perintah pemeriksaan yang dijalankan dan hasilnya.
5. Pengujian yang berhasil/gagal/belum dilakukan.
6. Risiko atau masalah yang masih ada.
7. Instruksi langkah berikutnya untuk pengguna.

Jangan pernah mengklaim aplikasi sudah selesai atau sinkronisasi sudah berhasil tanpa bukti hasil pengujian.

## 8. Instruksi Mulai Sekarang

Mulai hanya dengan **Fase 0 — Audit dan Analisis Workspace**. Baca lima dokumen, periksa folder proyek yang sedang terbuka, dan berikan laporan kesiapan. Jangan mulai menulis fitur atau melanjutkan ke Fase 1 sebelum pengguna menyetujui hasil Fase 0.
