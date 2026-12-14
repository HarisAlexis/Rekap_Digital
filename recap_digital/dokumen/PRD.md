# PRD — PENTOL ASIK DIGITAL

**Versi:** 1.0  
**Status:** Dasar kebutuhan produk  
**Platform:** Android dan Web  
**Bahasa aplikasi:** Indonesia  
**Zona waktu:** Asia/Jakarta (WIB)  

## 1. Ringkasan Produk

PENTOL ASIK DIGITAL adalah aplikasi untuk membantu pemilik usaha mengelola penjualan, pengeluaran, dan setoran dari banyak gerobak pentol. Aplikasi digunakan oleh dua jenis pengguna: Admin/Pemilik dan Penjual.

Admin merupakan satu-satunya pihak yang boleh memasukkan, mengubah, dan menghapus/membatalkan data keuangan. Penjual hanya dapat melihat data setoran yang terkait dengan akun dan gerobak yang ditugaskan kepadanya.

## 2. Tujuan

- Memusatkan pencatatan penjualan, pengeluaran, dan setoran setiap gerobak.
- Mengurangi kesalahan hitung dan pencatatan setoran ganda.
- Memudahkan pemilik memantau hasil setoran tiap gerobak.
- Memberi penjual akses terbatas untuk melihat hasil setorannya sendiri.
- Tetap memungkinkan Admin mencatat transaksi saat internet terputus.
- Menyediakan laporan harian, mingguan, dan bulanan.

## 3. Platform dan Teknologi yang Ditetapkan

- Aplikasi: Flutter dan Dart.
- Target: Android dan Web responsif.
- Database lokal Android: SQLite.
- Penyimpanan lokal/cache Web: IndexedDB atau teknologi lokal Web yang kompatibel.
- Database pusat: SQLite pada server, diakses hanya melalui Backend API.
- Backend API: REST API. Rekomendasi implementasi awal: Node.js + Express; periksa lingkungan proyek sebelum membuat backend.
- Semua perangkat memakai database pusat sebagai sumber data bersama ketika online.

**Penting:** SQLite lokal di HP/laptop bukan database bersama. Jangan membuka file database server langsung ke klien. Komunikasi semua klien harus melalui API. Untuk penggunaan awal dengan satu Admin yang menulis data, SQLite server dapat dipakai dengan transaksi dan backup yang benar. Jika beban dan konkurensi meningkat, dokumentasikan risiko serta rekomendasi migrasi, tetapi jangan mengganti database tanpa persetujuan pengguna.

## 4. Jenis Pengguna

### 4.1 Admin/Pemilik

Admin memiliki hak untuk:
- Melihat seluruh gerobak dan seluruh laporan.
- Membuat, mengubah, mengaktifkan, dan menonaktifkan data gerobak.
- Membuat dan mengelola akun penjual serta penempatan penjual ke gerobak.
- Memasukkan dan mengubah penjualan, pengeluaran, dan setoran.
- Melihat status setoran, selisih, dan riwayat transaksi.
- Mengekspor laporan ke PDF dan Excel.
- Melihat audit log dan status sinkronisasi.
- Melakukan pencatatan transaksi offline pada perangkat Admin yang sudah terdaftar/login sebelumnya.

### 4.2 Penjual

Penjual hanya dapat:
- Login dengan akun masing-masing.
- Melihat gerobak yang ditugaskan kepadanya.
- Melihat hasil setoran, status, dan riwayat setoran miliknya.
- Melihat laporan pribadi berdasarkan tanggal dan sesi.
- Membaca data yang telah tersimpan di perangkat saat offline.

Penjual tidak boleh membuat, mengubah, menghapus, atau membatalkan data keuangan. Penjual tidak boleh melihat data gerobak/penjual lain.

## 5. Ketentuan Gerobak dan Penjual

- Jumlah gerobak dinamis; tidak dibatasi lima gerobak.
- Gerobak dapat diaktifkan atau dinonaktifkan tanpa menghapus riwayat transaksi.
- Akun penjual dapat ditugaskan ke satu atau beberapa gerobak melalui tabel penugasan.
- Riwayat setoran lama tetap tersimpan meskipun gerobak atau akun penjual dinonaktifkan.
- Hanya Admin yang dapat mengatur penugasan.

## 6. Jadwal Setoran

Setiap gerobak mempunyai dua sesi per tanggal:

| Sesi | Jadwal WIB |
|---|---|
| Sesi 1 | 08.00–14.00 |
| Sesi 2 | 14.00–20.00 |

Gunakan zona waktu `Asia/Jakarta`. Simpan tanggal operasional secara konsisten dan tampilkan tanggal/waktu dalam WIB. Batas akhir sesi diperlakukan sebagai batas waktu; aturan tepat menit pergantian sesi harus konsisten pada UI dan backend.

## 7. Data Keuangan dan Rumus

Untuk setiap gerobak, tanggal, dan sesi, Admin mencatat:
- Total penjualan.
- Total pengeluaran.
- Setoran seharusnya (dihitung otomatis).
- Setoran aktual (boleh belum diisi/null).
- Selisih (dihitung otomatis setelah setoran aktual tersedia).

Rumus:

`setoran_seharusnya = total_penjualan - total_pengeluaran`

`selisih = setoran_aktual - setoran_seharusnya`

Interpretasi:
- Selisih `0`: sesuai.
- Selisih kurang dari `0`: kurang setor.
- Selisih lebih dari `0`: lebih setor.
- Setoran aktual `null`: belum setor; jangan dianggap Rp0.

Simpan nominal Rupiah sebagai bilangan bulat (integer), bukan floating point. Jangan menyamakan omzet, pengeluaran, setoran seharusnya, setoran aktual, dan selisih.

Status setoran dan status rekonsiliasi sebaiknya dipisahkan:
- Status setoran: `belum_setor` atau `sudah_setor`.
- Status rekonsiliasi: `belum_diperiksa`, `sesuai`, `kurang`, atau `lebih`.
- Keterlambatan ditentukan dari waktu setoran dibanding batas sesi dan ditampilkan sebagai indikator terpisah. Jangan menyimpulkan terlambat hanya dari data yang belum disinkronkan.

## 8. Aturan Validasi

- Satu catatan keuangan per kombinasi gerobak + tanggal + sesi; cegah duplikasi dengan UNIQUE constraint di backend.
- Penjual tidak dapat membuat atau mengubah data walaupun mencoba memanggil API secara langsung.
- Nilai Rupiah tidak boleh negatif kecuali ada kebutuhan koreksi khusus yang disetujui Admin dan tercatat di audit log.
- Perubahan transaksi wajib mencatat pengguna, waktu, nilai sebelum, dan nilai sesudah.
- Penghapusan transaksi keuangan menggunakan pembatalan/soft delete, bukan penghapusan permanen tanpa jejak.
- Catatan setoran yang belum diisi harus tetap berbeda dari setoran aktual Rp0.

## 9. Fitur Utama

1. Login dan logout.
2. Dashboard Admin: ringkasan penjualan, pengeluaran, setoran, selisih, status setoran, dan grafik.
3. Dashboard Penjual: ringkasan dan riwayat setoran milik sendiri.
4. Manajemen gerobak.
5. Manajemen akun dan penugasan penjual.
6. Input dan pengelolaan penjualan, pengeluaran, dan setoran oleh Admin.
7. Laporan harian, mingguan, dan bulanan.
8. Filter tanggal, gerobak, dan sesi (sesuai hak akses).
9. Ekspor PDF dan Excel.
10. Mode offline Admin dengan antrean sinkronisasi.
11. Mode offline Penjual yang hanya menampilkan data pribadi yang telah tersimpan.
12. Audit log dan indikator status sinkronisasi.

## 10. Ketentuan Offline dan Online

- Login pertama kali dan aktivasi perangkat memerlukan internet.
- Admin yang sudah login pada perangkat tepercaya dapat melanjutkan pencatatan offline sesuai kebijakan sesi lokal.
- Data perubahan offline Admin disimpan lokal dan masuk antrean sinkronisasi.
- Penjual tidak boleh mengubah data, baik online maupun offline.
- Penjual offline hanya melihat data miliknya yang sebelumnya berhasil diunduh/disimpan pada perangkat tersebut.
- Perubahan baru Admin tidak dapat terlihat oleh perangkat Penjual sampai koneksi tersedia dan sinkronisasi berhasil.
- Jangan menghapus antrean lokal sebelum server mengonfirmasi operasi tersimpan.
- Server tetap memvalidasi peran Admin, keunikan transaksi, dan aturan bisnis saat sinkronisasi.

## 11. Laporan

Sediakan laporan harian, mingguan, dan bulanan. Admin dapat memfilter seluruh gerobak, tanggal, dan sesi. Penjual hanya dapat memfilter data miliknya. Laporan minimal menampilkan penjualan, pengeluaran, setoran seharusnya, setoran aktual, selisih, dan status. Sediakan ekspor PDF dan Excel.

## 12. Kriteria Penerimaan

Aplikasi dianggap memenuhi kebutuhan dasar jika:
- Berjalan pada Android dan Web.
- Admin dapat mengelola seluruh gerobak dan data keuangan.
- Penjual hanya dapat melihat data setoran miliknya sendiri.
- Penjual tidak dapat mengubah data melalui UI maupun API.
- Rumus dan status keuangan benar, termasuk perlakuan setoran kosong/null.
- Duplikasi gerobak/tanggal/sesi ditolak.
- Admin dapat mencatat transaksi offline dan menyinkronkannya tanpa duplikasi.
- Penjual dapat melihat data pribadi yang tersimpan saat offline.
- Laporan dan ekspor berfungsi.
- Pengujian dilakukan pada Android dan Web.
