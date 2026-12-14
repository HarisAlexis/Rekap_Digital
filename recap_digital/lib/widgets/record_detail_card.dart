import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../models/daily_record_model.dart';
import '../utils/formatters.dart';
import 'status_badge.dart';

/// Kartu rincian catatan harian yang rapi, terstruktur, dan menampilkan catatan.
class RecordDetailCard extends StatelessWidget {
  const RecordDetailCard({
    super.key,
    required this.record,
    required this.cartName,
    this.isVendorView = false,
    this.onEdit,
    this.onVoid,
  });

  final DailyRecordModel record;
  final String cartName;
  final bool isVendorView;
  final VoidCallback? onEdit;
  final VoidCallback? onVoid;

  @override
  Widget build(BuildContext context) {
    final diff = record.differenceAmount;
    final diffColor = diff == null
        ? AppColors.textSecondary
        : (diff < 0
              ? AppColors.redWarning
              : (diff > 0 ? AppColors.orangeAccent : AppColors.greenSuccess));

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cartName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatTanggalIndonesia(record.businessDate)} • ${record.session.fullLabel}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  alignment: WrapAlignment.end,
                  children: [
                    StatusBadge.deposit(record.depositStatus),
                    StatusBadge.reconciliation(record.reconciliationStatus),
                    if (record.isLate) StatusBadge.lateIndicator(),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                if (!isVendorView)
                  _metric('Penjualan', formatRupiah(record.salesAmount)),
                if (!isVendorView)
                  _metric('Pengeluaran', formatRupiah(record.expenseAmount)),
                _metric('Seharusnya', formatRupiah(record.expectedDeposit)),
                _metric(
                  'Aktual',
                  record.actualDeposit == null
                      ? 'Belum setor'
                      : formatRupiah(record.actualDeposit!),
                ),
                _metric(
                  'Selisih',
                  diff == null ? '-' : formatRupiah(diff),
                  valueColor: diffColor,
                ),
              ],
            ),
            if (record.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.notes_rounded,
                      size: 16,
                      color: AppColors.purpleMid,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Catatan: ${record.notes}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (onEdit != null || onVoid != null) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onEdit != null)
                    TextButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Ubah / Setoran'),
                    ),
                  if (onVoid != null) ...[
                    const SizedBox(width: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.redWarning,
                      ),
                      onPressed: onVoid,
                      icon: const Icon(Icons.cancel_outlined, size: 17),
                      label: const Text('Batalkan'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, {Color? valueColor}) {
    return SizedBox(
      width: 112,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
