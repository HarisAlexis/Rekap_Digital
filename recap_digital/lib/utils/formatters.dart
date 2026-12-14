import 'package:intl/intl.dart';

/// Sesi operasional harian (WIB / Asia/Jakarta) sesuai PRD.md & DATABASE.md.
enum WorkSession {
  session1('session_1', 'Sesi 1', '08.00–14.00 WIB'),
  session2('session_2', 'Sesi 2', '14.00–20.00 WIB');

  const WorkSession(this.code, this.shortLabel, this.timeRange);
  final String code;
  final String shortLabel;
  final String timeRange;

  String get fullLabel => '$shortLabel ($timeRange)';

  static WorkSession fromCode(String code) {
    return code == 'session_2' ? WorkSession.session2 : WorkSession.session1;
  }
}

/// Status setoran terpisah dari status rekonsiliasi sesuai PRD.md.
enum DepositStatus {
  belumSetor('belum_setor', 'Belum Setor'),
  sudahSetor('sudah_setor', 'Sudah Setor');

  const DepositStatus(this.code, this.label);
  final String code;
  final String label;
}

/// Status rekonsiliasi selisih setoran sesuai PRD.md.
enum ReconciliationStatus {
  belumDiperiksa('belum_diperiksa', 'Belum Diperiksa'),
  sesuai('sesuai', 'Sesuai'),
  kurang('kurang', 'Kurang Setor'),
  lebih('lebih', 'Lebih Setor');

  const ReconciliationStatus(this.code, this.label);
  final String code;
  final String label;
}

/// Indikator status koneksi & sinkronisasi sesuai AGENTS.md & ARCHITECTURE.md.
enum SyncIndicatorStatus {
  online('Online'),
  offline('Offline'),
  pending('Menunggu Sinkronisasi'),
  syncing('Sedang Sinkronisasi'),
  synced('Sinkronisasi Berhasil'),
  failed('Sinkronisasi Gagal');

  const SyncIndicatorStatus(this.label);
  final String label;
}

final NumberFormat _rupiahIntFormatter = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp',
  decimalDigits: 0,
);

/// Format nominal Rupiah integer tanpa spasi berlebih, contoh: Rp350.000.
String formatRupiah(int amount) {
  return _rupiahIntFormatter.format(amount);
}

/// Format tanggal operasional YYYY-MM-DD menjadi format Indonesia, contoh: 14 Des 2026.
String formatTanggalIndonesia(String yyyyMmDd) {
  try {
    final dt = DateTime.parse(yyyyMmDd);
    return DateFormat('dd MMM yyyy', 'id_ID').format(dt);
  } catch (_) {
    return yyyyMmDd;
  }
}

/// Mengembalikan tanggal operasional hari ini (YYYY-MM-DD) dalam zona Asia/Jakarta.
String todayJakartaDate([DateTime? now]) {
  final jakarta = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 7));
  final y = jakarta.year.toString().padLeft(4, '0');
  final m = jakarta.month.toString().padLeft(2, '0');
  final d = jakarta.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}
