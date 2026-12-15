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
      child: Row(
        children: [
          const Icon(
            Icons.offline_pin_rounded,
            size: 17,
            color: AppColors.orangeAccent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Mode Offline • Tersimpan di $storageLabel',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.navyPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
