import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/records_provider.dart';
import '../widgets/connection_banner.dart';
import '../widgets/state_views.dart';
import 'reports_screen.dart';

/// Dashboard Penjual — hanya menampilkan gerobak dan setoran milik akun sendiri (hanya-baca).
class VendorDashboardScreen extends StatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  State<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends State<VendorDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<RecordsProvider>().loadData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final prov = context.watch<RecordsProvider>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: const BoxDecoration(gradient: AppColors.brandGradient),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'REKAP DIGITAL',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              '${user.name} • ${user.role.label}',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Kembali ke Admin',
            onPressed: auth.switchToAdmin,
            icon: const Icon(Icons.admin_panel_settings_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              children: [
                ConnectionBanner(status: auth.syncStatus, isDemoMode: false),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.navyPrimary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(
                      color: AppColors.navyPrimary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        color: AppColors.navyPrimary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Gerobak Anda: ${prov.carts.isEmpty ? '-' : prov.carts.map((c) => c.cartName).join(', ')} (Hanya-baca)',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (prov.loading) const LinearProgressIndicator(),
          if (prov.error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: ErrorStateView(
                message: prov.error!,
                onRetry: prov.loadData,
              ),
            ),
          const Expanded(child: ReportsScreen(isVendorView: true)),
        ],
      ),
    );
  }
}
