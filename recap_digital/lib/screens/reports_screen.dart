import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/records_provider.dart';
import '../services/report_service.dart';
import '../utils/formatters.dart';
import '../widgets/records_chart.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../widgets/summary_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, this.isVendorView = false});

  final bool isVendorView;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.harian;
  String _anchorDate = todayJakartaDate();
  String? _cartFilter;
  WorkSession? _sessionFilter;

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
    final cartMap = {for (final c in prov.carts) c.id: c.cartName};

    final filtered = ReportService.filterRecords(
      prov.records,
      period: _period,
      anchorDate: _anchorDate,
      cartId: _cartFilter,
      session: _sessionFilter,
    );

    final totalSales = filtered.fold(0, (s, e) => s + e.salesAmount);
    final totalExpense = filtered.fold(0, (s, e) => s + e.expenseAmount);
    final totalActual = filtered.fold(0, (s, e) => s + (e.actualDeposit ?? 0));
    final totalDiff = filtered.fold(0, (s, e) => s + (e.differenceAmount ?? 0));

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<ReportPeriod>(
                  segments: ReportPeriod.values
                      .map((p) => ButtonSegment(value: p, label: Text(p.label)))
                      .toList(),
                  selected: {_period},
                  onSelectionChanged: (s) => setState(() => _period = s.first),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final dt = await showDatePicker(
                      context: context,
                      initialDate:
                          DateTime.tryParse(_anchorDate) ?? DateTime.now(),
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (dt != null) {
                      setState(
                        () =>
                            _anchorDate = dt.toIso8601String().substring(0, 10),
                      );
                    }
                  },
                  icon: const Icon(Icons.date_range, size: 18),
                  label: Text(formatTanggalIndonesia(_anchorDate)),
                ),
                if (!widget.isVendorView)
                  DropdownButton<String?>(
                    value: _cartFilter,
                    hint: const Text('Semua Gerobak'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Semua Gerobak'),
                      ),
                      ...prov.carts.map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.cartName),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _cartFilter = v),
                  ),
                DropdownButton<WorkSession?>(
                  value: _sessionFilter,
                  hint: const Text('Semua Sesi'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Semua Sesi')),
                    DropdownMenuItem(
                      value: WorkSession.session1,
                      child: Text('Sesi 1 (08–14)'),
                    ),
                    DropdownMenuItem(
                      value: WorkSession.session2,
                      child: Text('Sesi 2 (14–20)'),
                    ),
                  ],
                  onChanged: (v) => setState(() => _sessionFilter = v),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => ReportService.exportPdf(
                    period: _period,
                    anchorDate: _anchorDate,
                    records: filtered,
                    cartNames: cartMap,
                    actorName: auth.currentUser?.name ?? '-',
                    isVendorView: widget.isVendorView,
                  ),
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('Ekspor PDF'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    try {
                      final out = await ReportService.exportExcel(
                        period: _period,
                        anchorDate: _anchorDate,
                        records: filtered,
                        cartNames: cartMap,
                        isVendorView: widget.isVendorView,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Excel diekspor: $out')),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Gagal ekspor Excel: $e')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.table_chart),
                  label: const Text('Ekspor Excel'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (!widget.isVendorView)
              SizedBox(
                width: 220,
                child: SummaryCard(
                  title: 'Penjualan (${_period.label})',
                  value: formatRupiah(totalSales),
                  icon: Icons.point_of_sale,
                  accentColor: AppColors.navyPrimary,
                ),
              ),
            if (!widget.isVendorView)
              SizedBox(
                width: 220,
                child: SummaryCard(
                  title: 'Pengeluaran (${_period.label})',
                  value: formatRupiah(totalExpense),
                  icon: Icons.money_off,
                  accentColor: AppColors.orangeAccent,
                ),
              ),
            SizedBox(
              width: 220,
              child: SummaryCard(
                title: 'Setoran Aktual (${_period.label})',
                value: formatRupiah(totalActual),
                icon: Icons.payments_outlined,
                accentColor: AppColors.greenSuccess,
              ),
            ),
            SizedBox(
              width: 220,
              child: SummaryCard(
                title: 'Selisih (${_period.label})',
                value: formatRupiah(totalDiff),
                icon: Icons.balance,
                accentColor: totalDiff < 0
                    ? AppColors.redWarning
                    : AppColors.greenSuccess,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        RecordsChart(
          records: filtered,
          cartNames: cartMap,
          isVendorView: widget.isVendorView,
        ),
        const SizedBox(height: 14),
        if (filtered.isEmpty)
          const EmptyStateView(
            title: 'Tidak Ada Data',
            message: 'Tidak ada catatan pada periode atau filter yang dipilih.',
          )
        else
          ...filtered.map(
            (r) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          '${cartMap[r.cartId] ?? r.cartId} • ${formatTanggalIndonesia(r.businessDate)} (${r.session.shortLabel})',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            StatusBadge.deposit(r.depositStatus),
                            StatusBadge.reconciliation(r.reconciliationStatus),
                            if (r.isLate) StatusBadge.lateIndicator(),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${widget.isVendorView ? '' : 'Penjualan: ${formatRupiah(r.salesAmount)} | Keluar: ${formatRupiah(r.expenseAmount)} | '}'
                      'Seharusnya: ${formatRupiah(r.expectedDeposit)} | '
                      'Aktual: ${r.actualDeposit == null ? 'Belum setor' : formatRupiah(r.actualDeposit!)} | '
                      'Selisih: ${r.differenceAmount == null ? '-' : formatRupiah(r.differenceAmount!)}',
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
