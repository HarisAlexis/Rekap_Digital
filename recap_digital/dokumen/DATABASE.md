# DATABASE — PENTOL ASIK DIGITAL

**Versi:** 1.0  
**Database pusat:** SQLite pada server melalui Backend API  
**Penyimpanan lokal:** SQLite Android; IndexedDB/solusi kompatibel pada Web.

## 1. Prinsip Database

- Database pusat menjadi sumber data bersama.
- Klien tidak terhubung langsung ke file SQLite server.
- Semua query dan mutasi pusat dilakukan melalui Backend API.
- Nominal uang disimpan sebagai INTEGER dalam Rupiah.
- Gunakan tanggal operasional `YYYY-MM-DD` dan waktu ISO 8601; aturan bisnis menggunakan `Asia/Jakarta`.
- Gunakan UUID untuk identitas data yang perlu disinkronkan.
- Terapkan foreign key, indeks, validasi, dan transaksi database.

## 2. Tabel Inti

### 2.1 `users`

| Kolom | Tipe | Keterangan |
|---|---|---|
| id | TEXT | Primary key UUID |
| name | TEXT | Nama pengguna |
| username | TEXT | Unik untuk login |
| password_hash | TEXT | Hash password; server saja |
| role | TEXT | `admin` atau `vendor` |
| is_active | INTEGER | 1 aktif, 0 nonaktif |
| created_at | TEXT | Waktu dibuat |
| updated_at | TEXT | Waktu diubah |

Jangan kirim `password_hash` ke aplikasi klien. Untuk versi awal, tetapkan aturan jumlah Admin secara eksplisit; jangan membuat pendaftaran publik yang dapat memilih role Admin.

### 2.2 `carts`

| Kolom | Tipe | Keterangan |
|---|---|---|
| id | TEXT | Primary key UUID |
| cart_code | TEXT | Kode gerobak unik |
| cart_name | TEXT | Nama gerobak |
| description | TEXT | Opsional |
| is_active | INTEGER | Status aktif |
| created_at | TEXT | Waktu dibuat |
| updated_at | TEXT | Waktu diubah |

### 2.3 `vendor_cart_assignments`

| Kolom | Tipe | Keterangan |
|---|---|---|
| id | TEXT | Primary key UUID |
| user_id | TEXT | FK ke users |
| cart_id | TEXT | FK ke carts |
| valid_from | TEXT | Awal penugasan |
| valid_until | TEXT | Akhir penugasan, boleh null |
| is_active | INTEGER | Status penugasan |
| created_at | TEXT | Waktu dibuat |

Sediakan indeks untuk `user_id`, `cart_id`, dan status. Riwayat penugasan jangan dihapus agar laporan historis tetap dapat ditelusuri.

### 2.4 `daily_records`

Satu baris mewakili satu gerobak pada satu tanggal dan satu sesi.

| Kolom | Tipe | Keterangan |
|---|---|---|
| id | TEXT | Primary key UUID |
| cart_id | TEXT | FK ke carts |
| business_date | TEXT | Tanggal operasional `YYYY-MM-DD` |
| session | TEXT | `session_1` atau `session_2` |
| sales_amount | INTEGER | Total penjualan, default 0 setelah catatan dibuat |
| expense_amount | INTEGER | Total pengeluaran, default 0 setelah catatan dibuat |
| expected_deposit | INTEGER | Penjualan - pengeluaran, dihitung/validasi server |
| actual_deposit | INTEGER | Setoran aktual; NULL jika belum setor |
| difference_amount | INTEGER | Aktual - seharusnya; NULL jika aktual NULL |
| deposited_at | TEXT | Waktu setoran aktual, NULL jika belum setor |
| notes | TEXT | Catatan opsional |
| record_version | INTEGER | Versi untuk deteksi konflik |
| created_by | TEXT | FK ke users (Admin) |
| updated_by | TEXT | FK ke users (Admin) |
| created_at | TEXT | Waktu dibuat |
| updated_at | TEXT | Waktu diubah |
| is_void | INTEGER | 1 jika dibatalkan, 0 jika aktif |

Constraint wajib: `UNIQUE(cart_id, business_date, session)` untuk catatan aktif/record utama sesuai strategi soft-delete yang diterapkan. Satu catatan yang dibatalkan tidak boleh membuat duplikasi aktif tanpa aturan reaktivasi yang jelas.

Validasi:
- `sales_amount >= 0` dan `expense_amount >= 0`.
- `actual_deposit` boleh NULL; jika terisi harus `>= 0`.
- `expected_deposit = sales_amount - expense_amount`.
- `difference_amount = actual_deposit - expected_deposit` jika actual_deposit tidak NULL; selain itu NULL.
- Jangan mengubah NULL menjadi 0 untuk setoran yang belum dilakukan.
- Backend menghitung ulang angka turunan; jangan mempercayai angka hitungan yang dikirim klien.

### 2.5 `audit_logs`

| Kolom | Tipe | Keterangan |
|---|---|---|
| id | TEXT | Primary key UUID |
| actor_user_id | TEXT | FK ke users |
| entity_type | TEXT | Jenis data yang berubah |
| entity_id | TEXT | ID data terkait |
| action | TEXT | `create`, `update`, `void`, `restore`, dll. |
| before_json | TEXT | Snapshot sebelum perubahan |
| after_json | TEXT | Snapshot sesudah perubahan |
| created_at | TEXT | Waktu kejadian |
| source | TEXT | `online` atau `offline_sync` |

Audit log dibuat server untuk setiap mutasi yang diterima. Log tidak boleh dapat diubah oleh Penjual.

### 2.6 `sync_operations`

| Kolom | Tipe | Keterangan |
|---|---|---|
| id | TEXT | UUID/idempotency key |
| device_id | TEXT | Identitas perangkat terdaftar |
| user_id | TEXT | Pengguna yang melakukan operasi |
| operation_type | TEXT | Jenis operasi |
| entity_id | TEXT | ID data terkait |
| payload_hash | TEXT | Pemeriksaan konsistensi payload |
| status | TEXT | `accepted`, `rejected`, `processed` |
| received_at | TEXT | Waktu diterima server |
| processed_at | TEXT | Waktu diproses |
| response_json | TEXT | Hasil/konflik untuk klien |

Gunakan idempotency key agar retry operasi yang sama tidak membuat transaksi ganda.

## 3. Relasi

```text
users 1---N vendor_cart_assignments N---1 carts
carts 1---N daily_records
users 1---N daily_records (created_by / updated_by)
users 1---N audit_logs
users 1---N sync_operations
```

## 4. Indeks dan Constraint

Minimal buat:
- UNIQUE `users.username`.
- UNIQUE `carts.cart_code`.
- UNIQUE kombinasi `daily_records(cart_id, business_date, session)` sesuai kebijakan soft-delete.
- INDEX `daily_records(business_date)`.
- INDEX `daily_records(cart_id, business_date)`.
- INDEX `vendor_cart_assignments(user_id, is_active)`.
- INDEX `audit_logs(entity_type, entity_id, created_at)`.
- INDEX `sync_operations(device_id, received_at)`.

Aktifkan foreign key SQLite. Gunakan transaksi untuk operasi tulis yang mengubah lebih dari satu tabel.

## 5. Aturan Hak Akses Data

- Admin boleh membaca semua catatan dan melakukan mutasi melalui API.
- Penjual hanya boleh membaca `daily_records` untuk gerobak dengan penugasan aktif/valid yang terhubung ke akunnya.
- Penjual tidak boleh membuat, mengubah, membatalkan, atau menghapus `daily_records`.
- Filter akses harus dilakukan backend untuk setiap request, bukan hanya pada query UI.
- Jangan mengirim semua data gerobak ke perangkat Penjual lalu menyembunyikannya di frontend.

## 6. Penyimpanan Lokal Perangkat

### Android

Gunakan SQLite lokal untuk cache data, antrean operasi Admin, metadata sinkronisasi, serta data yang diperlukan untuk tampilan offline.

### Web

Gunakan IndexedDB atau solusi lokal browser yang kompatibel dan persisten. Abstraksikan penyimpanan melalui interface/repository supaya UI tidak bergantung pada jenis database lokal.

### Aturan cache

- Cache Admin dan Penjual dipisahkan menurut akun/perangkat.
- Cache Penjual hanya berisi data yang memang boleh dilihat akun tersebut.
- Jangan simpan password mentah atau secret server.
- Saat logout, hapus atau amankan data cache sesuai kebijakan perangkat bersama.
- Tandai perubahan Admin sebagai `pending`, `synced`, atau `failed`.
- Jangan menghapus antrean sebelum ada acknowledgement server.

## 7. Backup dan Pemulihan

- Backend membuat backup terjadwal dari database pusat.
- Simpan backup terpisah dari direktori database aktif.
- Jangan commit database produksi atau backup yang berisi data pribadi ke GitHub.
- Dokumentasikan prosedur restore dan uji pemulihan secara berkala.
