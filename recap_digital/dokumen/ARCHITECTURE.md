# ARCHITECTURE — PENTOL ASIK DIGITAL

**Versi:** 1.0  
**Platform:** Flutter Android dan Flutter Web  
**Pola:** client-server, repository pattern, offline-first.

## 1. Gambaran Arsitektur

```text
Flutter Android                         Flutter Web
  UI / Provider                           UI / Provider
  Repository                              Repository
  SQLite lokal                            IndexedDB / cache Web
       |                                      |
       +------------- HTTPS REST API --------+
                            |
                     Backend API
                 Auth + role authorization
                 business validation
                 sync + audit logging
                            |
                   SQLite database pusat
```

Database lokal setiap perangkat bukan database bersama. Database pusat adalah sumber data bersama ketika perangkat online. Semua akses ke database pusat wajib melalui Backend API.

## 2. Teknologi

- Frontend: Flutter + Dart.
- State management: Provider, kecuali proyek yang sudah memiliki pendekatan lain yang berfungsi dan terdokumentasi.
- Android local store: SQLite melalui package Flutter yang kompatibel, misalnya sqflite atau Drift.
- Web local store: IndexedDB atau implementasi SQLite WASM yang sudah diuji pada browser target. Jangan menganggap `sqflite` Android otomatis berjalan di Web.
- Backend: REST API. Rekomendasi awal Node.js + Express jika belum ada backend yang terpasang.
- Database pusat: SQLite pada server, diakses hanya oleh backend.
- Format uang: integer Rupiah.
- Zona waktu bisnis: Asia/Jakarta.

Sebelum memilih versi package, periksa versi stabil dan kompatibilitas Android/Web yang tersedia di lingkungan proyek. Jangan menyalin konfigurasi package yang sudah usang.

## 3. Komponen Frontend

Gunakan pemisahan tanggung jawab:
- `screens/` untuk halaman.
- `widgets/` untuk komponen UI reusable.
- `models/` untuk model data.
- `repositories/` untuk sumber data dan aturan pengambilan data.
- `services/` untuk API, autentikasi, sinkronisasi, dan ekspor.
- `local/` untuk penyimpanan lokal Android/Web.
- `providers/` untuk state management.
- `utils/` untuk format Rupiah, tanggal, validasi, dan konstanta.

UI tidak boleh mengakses database/API secara langsung. Semua perubahan melalui repository/service yang sesuai.

## 4. Backend API

Backend bertanggung jawab atas:
- Login, logout, refresh sesi, dan autentikasi.
- Otorisasi berdasarkan role dan penugasan gerobak.
- Validasi semua transaksi dan rumus keuangan.
- Pencegahan duplikasi transaksi.
- Penyediaan laporan sesuai hak akses.
- Menerima antrean sinkronisasi Admin.
- Audit log.
- Backup database dan pemulihan.

Endpoint boleh disusun RESTful, misalnya `/auth/login`, `/carts`, `/assignments`, `/records`, `/reports`, dan `/sync`. Endpoint final harus didokumentasikan dan tidak boleh mengandalkan penyaringan pada frontend saja.

## 5. Kebijakan Database Pusat

- File SQLite pusat hanya boleh dibaca/ditulis backend.
- Aktifkan foreign key dan transaksi database.
- Buat indeks untuk pencarian tanggal, gerobak, dan sesi.
- Beri unique constraint untuk `cart_id + business_date + session` pada catatan keuangan.
- Lakukan backup berkala dan sediakan uji restore.
- Jangan menyimpan database pusat di folder publik atau repository Git.
- Jangan menaruh credential server atau secret key di aplikasi Flutter.

SQLite pusat merupakan pilihan tahap awal untuk skala penggunaan kecil dan satu Admin utama yang melakukan penulisan. Backend harus menangani transaksi dan busy/lock secara benar. Jika jumlah penulis bersamaan atau beban meningkat, evaluasi database server-client seperti PostgreSQL; perubahan memerlukan persetujuan pemilik proyek.

## 6. Offline-First dan Sinkronisasi

### Admin
- Admin harus pernah login online dan perangkat telah dipercaya/diotorisasi sebelum penggunaan offline.
- Admin dapat membuat atau mengubah catatan keuangan secara offline sesuai hak akses lokal.
- Simpan perubahan lokal dan buat operasi sinkronisasi dengan UUID/idempotency key.
- Tampilkan `Menunggu sinkronisasi`, `Sedang sinkronisasi`, `Berhasil`, atau `Gagal`.
- Pertahankan antrean sampai server memberi konfirmasi.
- Ketika online, kirim antrean secara terurut dan terkontrol.

### Penjual
- Penjual tidak memiliki fungsi mutasi data.
- Penjual dapat membaca cache data yang sudah pernah diunduh untuk gerobak yang ditugaskan.
- Cache penjual hanya berisi data yang boleh dilihat akun tersebut.
- Data baru dari Admin baru tersedia setelah perangkat penjual online dan melakukan sinkronisasi.

### Validasi Server
- Server selalu memeriksa akun, role, penugasan, keunikan, dan aturan bisnis.
- Server menolak mutasi dari role Penjual.
- Operasi sinkronisasi harus idempotent agar retry tidak menggandakan transaksi.
- Konflik versi data tidak boleh ditimpa diam-diam; tampilkan untuk ditangani Admin.

## 7. Keamanan

- Simpan password dalam bentuk hash kuat di server; jangan simpan password teks biasa.
- Gunakan HTTPS untuk komunikasi online.
- Simpan token/sesi dengan penyimpanan aman yang sesuai platform.
- Jangan pernah memasukkan secret server atau kredensial database ke aplikasi klien.
- Jangan izinkan pengguna mengubah role sendiri.
- Terapkan role check dan cart assignment check pada setiap endpoint relevan.
- Batasi cache lokal penjual ke data miliknya dan bersihkan cache terkait saat logout/perubahan akun.
- Audit semua perubahan keuangan.
- Beri batas masa berlaku akses offline dan dokumentasikan kebijakan perangkat hilang.

## 8. Deployment

- Android dibangun sebagai APK/AAB.
- Flutter Web dibangun sebagai file web statis dan dipasang pada hosting yang mendukung HTTPS serta routing aplikasi.
- Backend dan database pusat harus di-host pada server yang mendukung proses backend dan penyimpanan persisten.
- GitHub digunakan untuk source control, bukan sebagai database pusat atau tempat menyimpan file database produksi.
- GitHub Pages saja tidak dapat menjalankan Backend API Node.js.
- Pilih hosting Web dan Backend sebelum publikasi; jangan mengklaim aplikasi online multi-perangkat berfungsi hanya dari hasil build frontend.

## 9. Struktur Folder yang Disarankan

```text
pentol_asik_digital/
├── AGENTS.md
├── PRD.md
├── DESIGN.md
├── ARCHITECTURE.md
├── DATABASE.md
├── pubspec.yaml
├── lib/
│   ├── main.dart
│   ├── app/
│   ├── config/
│   ├── models/
│   ├── providers/
│   ├── repositories/
│   ├── services/
│   ├── local/
│   ├── screens/
│   ├── widgets/
│   └── utils/
├── backend/
│   ├── src/
│   ├── database/
│   ├── tests/
│   └── README.md
├── assets/
└── test/
```

Sesuaikan dengan struktur workspace yang sudah ada; jangan menimpa atau menghapus file proyek yang sudah berfungsi tanpa pemeriksaan dan persetujuan.
