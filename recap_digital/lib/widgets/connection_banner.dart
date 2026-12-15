import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../providers/management_provider.dart';
import '../providers/records_provider.dart';
import '../services/backup_picker.dart';
import '../services/backup_service.dart';
import '../utils/formatters.dart';

class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({
    super.key,
    required this.status,
    this.pendingCount = 0,
    this.isDemoMode = false,
  });

  final SyncIndicatorStatus status;
  final int pendingCount;
  final bool isDemoMode;

  Future<void> _exportBackup(BuildContext context) async {
    final store = context.read<RecordsProvider>().localStore;
    try {
      final out = await BackupService.exportBackupFile(store);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup berhasil diekspor: $out'),
            backgroundColor: AppColors.greenSuccess,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal ekspor backup: $e'),
            backgroundColor: AppColors.redWarning,
          ),
        );
      }
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final recordsProv = context.read<RecordsProvider>();
    final mgmtProv = context.read<ManagementProvider>();
    String? jsonText;

    try {
      jsonText = await pickBackupJsonText();
    } on UnsupportedError {
      if (!context.mounted) return;
      jsonText = await _showPasteJsonDialog(context);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memilih berkas: $e'),
            backgroundColor: AppColors.redWarning,
          ),
        );
      }
      return;
    }

    if (jsonText == null || jsonText.trim().isEmpty || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Impor Data Backup?'),
        content: const Text(
          'Data gerobak dan catatan harian dari berkas backup akan dimuat ke perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Impor'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final summary = await BackupService.importBackupJson(
        recordsProv.localStore,
        jsonText,
      );
      await Future.wait([mgmtProv.loadAll(), recordsProv.loadData()]);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Impor berhasil: ${summary.cartsCount} gerobak & ${summary.recordsCount} catatan.',
            ),
            backgroundColor: AppColors.greenSuccess,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal impor backup: $e'),
            backgroundColor: AppColors.redWarning,
          ),
        );
      }
    }
  }

  Future<String?> _showPasteJsonDialog(BuildContext context) {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tempel Isi Backup JSON'),
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: 'Tempel isi berkas .json di sini...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storageLabel = kIsWeb
        ? 'Browser (Penyimpanan Lokal)'
        : 'Perangkat (SQLite)';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.navyPrimary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.offline_pin_rounded,
                size: 17,
                color: AppColors.orangeAccent,
              ),
              const SizedBox(width: 8),
              Text(
                'Mode Offline • Tersimpan di $storageLabel',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.navyPrimary,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _exportBackup(context),
                icon: const Icon(Icons.download_rounded, size: 16),
                label: const Text('Ekspor Backup'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _importBackup(context),
                icon: const Icon(Icons.upload_file_rounded, size: 16),
                label: const Text('Impor Backup'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
