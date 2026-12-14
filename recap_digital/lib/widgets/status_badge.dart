import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../utils/formatters.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;

  factory StatusBadge.deposit(DepositStatus status) {
    if (status == DepositStatus.sudahSetor) {
      return StatusBadge(
        label: status.label,
        color: AppColors.greenSuccess,
        icon: Icons.check_circle_outline,
      );
    }
    return StatusBadge(
      label: status.label,
      color: AppColors.orangeAccent,
      icon: Icons.hourglass_bottom,
    );
  }

  factory StatusBadge.reconciliation(ReconciliationStatus status) {
    return switch (status) {
      ReconciliationStatus.sesuai => StatusBadge(
        label: status.label,
        color: AppColors.greenSuccess,
        icon: Icons.verified_outlined,
      ),
      ReconciliationStatus.kurang => StatusBadge(
        label: status.label,
        color: AppColors.redWarning,
        icon: Icons.arrow_downward,
      ),
      ReconciliationStatus.lebih => StatusBadge(
        label: status.label,
        color: AppColors.orangeAccent,
        icon: Icons.arrow_upward,
      ),
      ReconciliationStatus.belumDiperiksa => StatusBadge(
        label: status.label,
        color: AppColors.textSecondary,
        icon: Icons.help_outline,
      ),
    };
  }

  factory StatusBadge.lateIndicator() {
    return const StatusBadge(
      label: 'Terlambat',
      color: AppColors.redWarning,
      icon: Icons.schedule,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
