import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/daily_record_model.dart';
import '../providers/auth_provider.dart';
import '../providers/records_provider.dart';
import '../utils/formatters.dart';
import '../widgets/connection_banner.dart';
import '../widgets/records_chart.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../widgets/summary_card.dart';
import 'cart_vendor_management_screen.dart';
import 'reports_screen.dart';
import 'transactions_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;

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
    final user = auth.currentUser!;
    final isDesktop = MediaQuery.of(context).size.width >= 840;

    const destinations = [
      NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard),
        label: 'Dashboard',
      ),
      NavigationDestination(
        icon: Icon(Icons.storefront_outlined),
        selectedIcon: Icon(Icons.storefront),
        label: 'Gerobak',
      ),
      NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long),
        label: 'Transaksi',
      ),
      NavigationDestination(
        icon: Icon(Icons.assessment_outlined),
        selectedIcon: Icon(Icons.assessment),
        label: 'Laporan',
      ),
      NavigationDestination(
        icon: Icon(Icons.sync_alt),
        selectedIcon: Icon(Icons.sync_alt),
        label: 'Sinkron',
      ),
    ];

    const pages = [
      _AdminOverviewTab(),
      CartVendorManagementScreen(),
      TransactionsScreen(),
      ReportsScreen(isVendorView: false),
      _AdminSyncTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PENTOL ASIK DIGITAL',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              '${user.name} • ${user.role.label}',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: () => context.read<RecordsProvider>().loadData(),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: () async {
              await context.read<RecordsProvider>().clearCacheOnLogout();
              await auth.logout();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Row(
        children: [
          if (isDesktop)
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              labelType: NavigationRailLabelType.all,
              destinations: destinations
                  .map(
                    (d) => NavigationRailDestination(
                      icon: d.icon,
                      selectedIcon: d.selectedIcon,
                      label: Text(d.label),
                    ),
                  )
                  .toList(),
            ),
          Expanded(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: ConnectionBanner(
                    status: auth.syncStatus,
                    pendingCount: auth.pendingQueueCount,
                    isDemoMode: false,
                  ),
                ),
                Expanded(child: pages[_selectedIndex]),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: destinations,
            ),
    );
  }
}

class _AdminOverviewTab extends StatelessWidget {
  const _AdminOverviewTab();

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<RecordsProvider>();
    final records = prov.records;
    final cartMap = {for (final c in prov.carts) c.id: c.cartName};

    final totalSales = records.fold(0, (sum, r) => sum + r.salesAmount);
    final totalExpense = records.fold(0, (sum, r) => sum + r.expenseAmount);
    final totalActual = records.fold(
      0,
      (sum, r) => sum + (r.actualDeposit ?? 0),
    );
    final totalDiff = records.fold(
      0,
      (sum, r) => sum + (r.differenceAmount ?? 0),
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (prov.loading) const LinearProgressIndicator(),
        if (prov.error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ErrorStateView(message: prov.error!, onRetry: prov.loadData),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : (constraints.maxWidth >= 560 ? 2 : 1);
            final cardWidth =
                (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: SummaryCard(
                    title: 'Total Penjualan',
                    value: formatRupiah(totalSales),
                    icon: Icons.point_of_sale,
                    accentColor: AppColors.navyPrimary,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: SummaryCard(
                    title: 'Total Pengeluaran',
                    value: formatRupiah(totalExpense),
                    icon: Icons.money_off,
                    accentColor: AppColors.orangeAccent,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: SummaryCard(
                    title: 'Setoran Aktual',
                    value: formatRupiah(totalActual),
                    icon: Icons.payments_outlined,
                    accentColor: AppColors.greenSuccess,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: SummaryCard(
                    title: 'Total Selisih',
                    value: formatRupiah(totalDiff),
                    icon: Icons.balance,
                    accentColor: totalDiff < 0
                        ? AppColors.redWarning
                        : AppColors.greenSuccess,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        RecordsChart(records: records, cartNames: cartMap),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Status Setoran Gerobak Terbaru',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (records.isEmpty)
          const EmptyStateView(
            title: 'Belum Ada Catatan',
            message: 'Tambahkan catatan harian pada menu Transaksi.',
          )
        else
          ...records
              .take(10)
              .map(
                (r) => _RecordStatusCard(
                  record: r,
                  cartName: cartMap[r.cartId] ?? r.cartId,
                ),
              ),
      ],
    );
  }
}

class _RecordStatusCard extends StatelessWidget {
  const _RecordStatusCard({required this.record, required this.cartName});

  final DailyRecordModel record;
  final String cartName;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '$cartName • ${record.session.fullLabel}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusBadge.deposit(record.depositStatus),
                    StatusBadge.reconciliation(record.reconciliationStatus),
                    if (record.isLate) StatusBadge.lateIndicator(),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Tanggal: ${formatTanggalIndonesia(record.businessDate)} | '
              'Penjualan: ${formatRupiah(record.salesAmount)} | '
              'Pengeluaran: ${formatRupiah(record.expenseAmount)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Seharusnya: ${formatRupiah(record.expectedDeposit)} | '
              'Aktual: ${record.actualDeposit == null ? 'Belum setor' : formatRupiah(record.actualDeposit!)} | '
              'Selisih: ${record.differenceAmount == null ? '-' : formatRupiah(record.differenceAmount!)}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminSyncTab extends StatelessWidget {
  const _AdminSyncTab();

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<RecordsProvider>();
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'Antrean Mutasi Lokal (${prov.syncQueue.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (prov.syncQueue.isEmpty)
          const EmptyStateView(
            title: 'Antrean Kosong',
            message: 'Semua perubahan lokal telah tersinkron dengan server.',
            icon: Icons.cloud_done_outlined,
          )
        else
          ...prov.syncQueue.map(
            (op) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  op.status == 'conflict'
                      ? Icons.warning_amber
                      : Icons.schedule_send,
                  color: op.status == 'conflict'
                      ? AppColors.redWarning
                      : AppColors.orangeAccent,
                ),
                title: Text('${op.operationType.toUpperCase()} (${op.status})'),
                subtitle: Text(
                  op.lastError.isNotEmpty ? op.lastError : op.createdAt,
                ),
                trailing: op.status == 'conflict'
                    ? TextButton(
                        onPressed: () => prov.resolveConflictUseServer(op),
                        child: const Text('Gunakan Versi Server'),
                      )
                    : null,
              ),
            ),
          ),
        const SizedBox(height: 16),
        Text(
          'Riwayat Sinkronisasi',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (prov.syncLogs.isEmpty)
          const EmptyStateView(
            title: 'Belum Ada Riwayat',
            message:
                'Log sinkronisasi akan muncul setelah proses sinkronisasi.',
            icon: Icons.history,
          )
        else
          ...prov.syncLogs.map(
            (log) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  log.status == 'success'
                      ? Icons.check_circle_outline
                      : (log.status == 'conflict'
                            ? Icons.warning_amber
                            : Icons.error_outline),
                  color: log.status == 'success'
                      ? AppColors.greenSuccess
                      : (log.status == 'conflict'
                            ? AppColors.orangeAccent
                            : AppColors.redWarning),
                ),
                title: Text(log.message),
                subtitle: Text(log.timestamp),
              ),
            ),
          ),
      ],
    );
  }
}
