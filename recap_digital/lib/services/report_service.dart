import 'package:excel/excel.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/daily_record_model.dart';
import '../utils/formatters.dart';
import 'file_saver.dart';

enum ReportPeriod {
  harian('Harian'),
  mingguan('Mingguan'),
  bulanan('Bulanan');

  const ReportPeriod(this.label);
  final String label;
}

class ReportService {
  ReportService._();

  static List<DailyRecordModel> filterRecords(
    List<DailyRecordModel> items, {
    required ReportPeriod period,
    required String anchorDate,
    String? cartId,
    WorkSession? session,
  }) {
    final anchor = DateTime.tryParse(anchorDate) ?? DateTime.now();
    return items.where((r) {
      if (r.isVoid) return false;
      if (cartId != null && r.cartId != cartId) return false;
      if (session != null && r.session != session) return false;
      final dt = DateTime.tryParse(r.businessDate);
      if (dt == null) return false;
      return switch (period) {
        ReportPeriod.harian => r.businessDate == anchorDate,
        ReportPeriod.mingguan =>
          anchor.difference(dt).inDays >= 0 && anchor.difference(dt).inDays < 7,
        ReportPeriod.bulanan =>
          dt.year == anchor.year && dt.month == anchor.month,
      };
    }).toList();
  }

  static Future<void> exportPdf({
    required ReportPeriod period,
    required String anchorDate,
    required List<DailyRecordModel> records,
    required Map<String, String> cartNames,
    required String actorName,
    bool isVendorView = false,
  }) async {
    final totalSales = records.fold(0, (s, e) => s + e.salesAmount);
    final totalExpense = records.fold(0, (s, e) => s + e.expenseAmount);
    final totalExpected = records.fold(0, (s, e) => s + e.expectedDeposit);
    final totalActual = records.fold(0, (s, e) => s + (e.actualDeposit ?? 0));
    final totalDiff = records.fold(0, (s, e) => s + (e.differenceAmount ?? 0));

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'PENTOL ASIK DIGITAL — LAPORAN ${period.label.toUpperCase()}',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Tanggal Acuan: ${formatTanggalIndonesia(anchorDate)} | Pengguna: $actorName | WIB',
                  style: const pw.TextStyle(
                    fontSize: 9.5,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                if (!isVendorView) _stat('Penjualan', formatRupiah(totalSales)),
                if (!isVendorView)
                  _stat('Pengeluaran', formatRupiah(totalExpense)),
                _stat('Seharusnya', formatRupiah(totalExpected)),
                _stat('Aktual', formatRupiah(totalActual)),
                _stat('Selisih', formatRupiah(totalDiff)),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8.5,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: [
              'Tanggal',
              'Gerobak',
              'Sesi',
              if (!isVendorView) 'Penjualan',
              if (!isVendorView) 'Pengeluaran',
              'Seharusnya',
              'Aktual',
              'Selisih',
              'Status',
            ],
            data: records
                .map(
                  (r) => [
                    r.businessDate,
                    cartNames[r.cartId] ?? r.cartId,
                    r.session.shortLabel,
                    if (!isVendorView) formatRupiah(r.salesAmount),
                    if (!isVendorView) formatRupiah(r.expenseAmount),
                    formatRupiah(r.expectedDeposit),
                    r.actualDeposit == null
                        ? 'Belum setor'
                        : formatRupiah(r.actualDeposit!),
                    r.differenceAmount == null
                        ? '-'
                        : formatRupiah(r.differenceAmount!),
                    '${r.depositStatus.label} (${r.reconciliationStatus.label})',
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (format) async => doc.save(),
      name: 'Laporan_Pentol_${period.label}_$anchorDate.pdf',
    );
  }

  static pw.Widget _stat(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
        ),
      ],
    );
  }

  static Future<String> exportExcel({
    required ReportPeriod period,
    required String anchorDate,
    required List<DailyRecordModel> records,
    required Map<String, String> cartNames,
    bool isVendorView = false,
  }) async {
    final excel = Excel.createExcel();
    final sheet = excel['Laporan Setoran'];
    excel.delete('Sheet1');

    sheet.appendRow([
      TextCellValue('Tanggal'),
      TextCellValue('Gerobak'),
      TextCellValue('Sesi'),
      if (!isVendorView) TextCellValue('Penjualan'),
      if (!isVendorView) TextCellValue('Pengeluaran'),
      TextCellValue('Setoran Seharusnya'),
      TextCellValue('Setoran Aktual'),
      TextCellValue('Selisih'),
      TextCellValue('Status Setoran'),
      TextCellValue('Rekonsiliasi'),
      TextCellValue('Terlambat'),
      TextCellValue('Catatan'),
    ]);

    for (final r in records) {
      sheet.appendRow([
        TextCellValue(r.businessDate),
        TextCellValue(cartNames[r.cartId] ?? r.cartId),
        TextCellValue(r.session.fullLabel),
        if (!isVendorView) IntCellValue(r.salesAmount),
        if (!isVendorView) IntCellValue(r.expenseAmount),
        IntCellValue(r.expectedDeposit),
        r.actualDeposit == null
            ? TextCellValue('Belum setor')
            : IntCellValue(r.actualDeposit!),
        r.differenceAmount == null
            ? TextCellValue('-')
            : IntCellValue(r.differenceAmount!),
        TextCellValue(r.depositStatus.label),
        TextCellValue(r.reconciliationStatus.label),
        TextCellValue(r.isLate ? 'Ya' : 'Tidak'),
        TextCellValue(r.notes),
      ]);
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw StateError('Gagal membuat berkas Excel');
    }
    return saveAndShareExcelBytes(
      bytes,
      'Laporan_Pentol_${period.label}_$anchorDate.xlsx',
    );
  }
}
