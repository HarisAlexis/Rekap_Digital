import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../providers/records_provider.dart';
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

  @override
  Widget build(BuildContext context) {
    final recordsProv = context.watch<RecordsProvider>();

    final (Color color, IconData icon) = switch (status) {
      SyncIndicatorStatus.online => (
        AppColors.greenSuccess,
        Icons.cloud_done_outlined,
      ),
      SyncIndicatorStatus.synced => (
        AppColors.greenSuccess,
        Icons.check_circle_outline,
      ),
      SyncIndicatorStatus.pending => (
        AppColors.orangeAccent,
        Icons.schedule_send,
      ),
      SyncIndicatorStatus.syncing => (AppColors.navyPrimary, Icons.sync),
      SyncIndicatorStatus.failed => (AppColors.redWarning, Icons.error_outline),
      SyncIndicatorStatus.offline => (AppColors.textSecondary, Icons.cloud_off),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: color.withValues(alpha: 0.35)),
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
              if (status == SyncIndicatorStatus.syncing)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              else
                Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Text(
                pendingCount > 0
                    ? '${status.label} • $pendingCount antrean'
                    : status.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilterChip(
                label: Text(
                  recordsProv.simulatedOffline
                      ? 'Offline (Simulasi)'
                      : 'Offline',
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: recordsProv.simulatedOffline,
                onSelected: (v) => recordsProv.setSimulatedOffline(v),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                onPressed: recordsProv.isSyncing ? null : recordsProv.syncNow,
                icon: const Icon(Icons.sync, size: 16),
                label: const Text('Sinkronkan'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
