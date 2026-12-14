# AGENTS.md — Aturan Kerja Antigravity

## Identitas Proyek

Nama aplikasi: **PENTOL ASIK DIGITAL**. Aplikasi pengelolaan penjualan, pengeluaran, dan setoran usaha gerobak pentol untuk Android dan Web.

## Dokumen Acuan

Sebelum mengubah atau membuat fitur, baca dan patuhi:
- `PRD.md`
- `DESIGN.md`
- `ARCHITECTURE.md`
- `DATABASE.md`

Jika dokumen bertentangan, jangan menebak. Laporkan konflik dan minta arahan. Jangan mengubah keputusan bisnis tanpa persetujuan pengguna.

## Keputusan yang Tidak Boleh Diubah Sepihak

- Framework: Flutter.
- Bahasa: Dart.
- Platform: Android dan Web.
- Database lokal Android: SQLite.
- Penyimpanan lokal Web: IndexedDB atau solusi Web kompatibel.
- Database pusat: SQLite di server melalui Backend API.
- Aplikasi mempunyai role Admin dan Penjual.
- Hanya Admin yang boleh memasukkan, mengubah, atau membatalkan data keuangan.
- Penjual hanya boleh melihat setoran miliknya sendiri.
- Admin dapat membuat/mengubah transaksi secara offline pada perangkat yang telah diotorisasi.
- Penjual offline hanya dapat melihat data pribadi yang sebelumnya tersimpan.
- Semua nominal menggunakan Rupiah integer.
- Zona waktu bisnis Asia/Jakarta.
- Sesi 1: 08.00–14.00 WIB; Sesi 2: 14.00–20.00 WIB.

## Aturan Keamanan

1. Jangan mengandalkan penyembunyian tombol/menu sebagai keamanan.
2. Periksa role dan penugasan gerobak di Backend API pada setiap endpoint.
3. Tolak semua mutasi keuangan dari Penjual, termasuk request API langsung.
4. Jangan membuat pilihan role bebas saat pendaftaran publik.
5. Jangan simpan password dalam teks biasa.
6. Jangan memasukkan database produksi, password, token, private key, atau secret ke Git.
7. Jangan mengekspos file SQLite pusat ke aplikasi klien.
8. Jangan mengirim seluruh data ke perangkat Penjual lalu menyaringnya hanya di UI.
9. Catat perubahan keuangan pada audit log.

## Aturan Keuangan

- `setoran_seharusnya = penjualan - pengeluaran`.
- `selisih = setoran_aktual - setoran_seharusnya`.
- Setoran aktual NULL berarti belum setor, bukan Rp0.
- Hitung ulang angka turunan dan validasi pada backend.
- Cegah duplikasi berdasarkan gerobak + tanggal + sesi.
- Jangan mencampur omzet, pengeluaran, setoran seharusnya, setoran aktual, dan selisih.
- Gunakan soft delete/pembatalan dengan audit log untuk data keuangan.

## Aturan Offline dan Sinkronisasi

- Perubahan offline hanya dapat dibuat Admin.
- Simpan operasi offline pada antrean lokal dengan UUID/idempotency key.
- Jangan hapus antrean sebelum server mengonfirmasi operasi.
- Retry sinkronisasi tidak boleh membuat data ganda.
- Tampilkan status pending, syncing, synced, dan failed.
- Server tetap memvalidasi role, data, dan aturan bisnis ketika sinkronisasi.
- Penjual tidak mempunyai antrean mutasi.

## Aturan Pengembangan

1. Periksa workspace sebelum membuat atau mengganti file.
2. Pertahankan kode yang sudah berfungsi; jangan menghapus pekerjaan sebelumnya tanpa alasan dan persetujuan.
3. Gunakan komponen reusable dan pemisahan UI, provider, repository, service, serta local storage.
4. Periksa kompatibilitas package untuk Android dan Web sebelum memasangnya.
5. Jangan menambah fitur di luar PRD tanpa memberi tahu pengguna.
6. Jangan membuat data contoh seolah-olah data produksi. Beri label DEMO jika memakai data dummy.
7. Tangani loading, error, data kosong, offline, dan gagal sinkronisasi.
8. Jangan mengklaim implementasi berhasil sebelum menjalankan pemeriksaan dan pengujian yang relevan.
9. Jangan mengubah konfigurasi hosting atau mengunggah data ke layanan eksternal tanpa arahan pengguna.
10. Jangan pernah menaruh secret backend di kode Flutter.

## Standar Pemeriksaan

Setelah setiap fase:
- Jalankan formatter.
- Jalankan `flutter analyze`.
- Jalankan unit/widget test yang relevan.
- Jalankan test backend jika backend berubah.
- Periksa build Android dan Web pada fase yang relevan.
- Laporkan file yang dibuat/diubah, perintah pemeriksaan, hasil, masalah tersisa, dan langkah berikutnya.

## Cara Bekerja dengan Pengguna

Pengguna masih belajar pemrograman. Jelaskan langkah dengan bahasa Indonesia sederhana, satu fase pada satu waktu, dan berikan perintah yang siap disalin. Jangan meminta pengguna mengedit banyak file secara manual jika Antigravity dapat melakukannya dengan aman.
