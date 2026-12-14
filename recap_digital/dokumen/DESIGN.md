# DESIGN — PENTOL ASIK DIGITAL

**Versi:** 1.0  
**Arah desain:** modern, bersih, profesional, mudah dipahami, dan responsif.

## 1. Prinsip Desain

- Utamakan keterbacaan angka dan status keuangan.
- Tampilan sederhana untuk pengguna yang tidak terbiasa dengan aplikasi kompleks.
- Gunakan komponen dan pola visual yang konsisten di semua halaman.
- Hindari tampilan terlalu ramai, efek berlebihan, dan animasi yang mengganggu.
- Tampilkan pesan kesalahan dan konfirmasi dalam bahasa Indonesia yang jelas.
- Pastikan tampilan nyaman di HP, tablet, dan desktop.

## 2. Identitas Visual

Gunakan palet awal berikut dan konsisten di seluruh aplikasi:

| Kegunaan | Warna |
|---|---|
| Navy utama | `#17324D` |
| Oranye aksen | `#F4A261` |
| Hijau berhasil | `#2A9D8F` |
| Merah peringatan | `#D9534F` |
| Latar terang | `#F5F7FA` |
| Permukaan/kartu | `#FFFFFF` |
| Teks utama | `#253247` |
| Teks sekunder | `#6B7280` |

Gunakan font sans-serif yang mudah dibaca, misalnya Inter atau Roboto. Periksa ketersediaan font sebelum menambahkannya ke aset.

## 3. Tata Letak Platform

### Android
- Gunakan navigasi bawah atau drawer sederhana sesuai jumlah menu.
- Form input nyaman disentuh dan memiliki label yang jelas.
- Gunakan kartu ringkasan yang tersusun satu atau dua kolom sesuai lebar layar.
- Pertahankan tombol tindakan utama mudah dijangkau.

### Web/Desktop
- Gunakan sidebar navigasi di sisi kiri.
- Gunakan header berisi nama aplikasi, identitas akun, dan status koneksi.
- Tabel dapat menggunakan lebar desktop dengan pencarian, filter, dan pagination.
- Pada layar sempit, ubah tabel menjadi kartu/list responsif atau sediakan scroll horizontal yang jelas.

## 4. Halaman Utama

### Login
- Logo/nama PENTOL ASIK DIGITAL.
- Input nama pengguna/email dan kata sandi.
- Tombol tampil/sembunyikan kata sandi.
- Pesan kesalahan yang mudah dipahami.
- Jangan menyediakan pilihan role bebas pada form login; role berasal dari akun yang sudah ditetapkan server.

### Dashboard Admin
- Kartu ringkasan penjualan, pengeluaran, setoran aktual, dan selisih.
- Grafik ringkasan berdasarkan tanggal.
- Tabel status setoran setiap gerobak.
- Filter tanggal, gerobak, dan sesi.
- Penanda transaksi yang belum disetor, kurang, lebih, atau sesuai.
- Status koneksi dan jumlah antrean sinkronisasi.

### Dashboard Penjual
- Tampilkan hanya gerobak yang ditugaskan kepada akun tersebut.
- Ringkasan setoran hari ini.
- Riwayat setoran pribadi.
- Filter tanggal dan sesi.
- Tidak menampilkan tombol tambah, edit, hapus, atau input transaksi.

### Manajemen Gerobak dan Penjual
- Tabel/list data, pencarian, status aktif/nonaktif.
- Form tambah dan edit hanya untuk Admin.
- Tampilkan penugasan penjual dengan jelas.

### Form Transaksi Admin
- Pilih gerobak, tanggal, dan sesi.
- Input total penjualan dan pengeluaran.
- Tampilkan setoran seharusnya secara otomatis.
- Input setoran aktual boleh kosong jika belum disetor.
- Tampilkan selisih dan status setelah setoran aktual diisi.
- Konfirmasi sebelum menyimpan atau membatalkan data.

### Laporan
- Filter rentang tanggal, gerobak, dan sesi.
- Ringkasan total dan tabel rincian.
- Tombol ekspor PDF dan Excel.
- Penjual hanya mendapatkan laporan data miliknya sendiri.

## 5. Komponen dan Status

Gunakan badge/status yang konsisten:
- Hijau: sesuai atau sinkronisasi berhasil.
- Merah: kurang setor atau sinkronisasi gagal.
- Oranye: belum setor, lebih setor, atau menunggu sinkronisasi (beri label teks yang jelas agar warna tidak menjadi satu-satunya penanda).
- Abu-abu: data nonaktif atau belum diperiksa.

Sediakan keadaan UI untuk loading, data kosong, error, offline, antrean sinkronisasi, dan berhasil.

## 6. Interaksi dan Aksesibilitas

- Berikan konfirmasi untuk pembatalan transaksi.
- Jangan gunakan warna saja untuk membedakan status; sertakan teks/ikon.
- Ukuran area sentuh pada Android harus nyaman.
- Form memiliki validasi di dekat kolom yang salah.
- Gunakan format Rupiah Indonesia, misalnya `Rp350.000`.
- Gunakan format tanggal Indonesia dan zona waktu WIB.
- Animasi transisi ringan dan singkat; sediakan pengalaman yang tetap nyaman bila animasi dinonaktifkan.

## 7. Konsistensi dan Responsivitas

Buat design tokens untuk warna, jarak, radius, tipografi, dan elevasi. Buat komponen reusable untuk kartu ringkasan, tabel, input Rupiah, badge status, dialog konfirmasi, indikator online/offline, dan pesan kosong/error. Uji minimal pada ukuran layar HP Android dan desktop browser.
