import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../config/app_theme.dart';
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
    final storageLabel = kIsWeb
        ? 'IndexedDB Lokal (Web/PWA)'
        : 'SQLite Lokal (Perangkat)';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.greenSuccess.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: AppColors.greenSuccess.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.storage_rounded,
            size: 18,
            color: AppColors.greenSuccess,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Mode Offline Mandiri • Data tersimpan aman di $storageLabel',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.greenSuccess,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
