import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/daily_record_model.dart';
import '../providers/records_provider.dart';
import '../utils/formatters.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String? _selectedCartId;
  String _businessDate = todayJakartaDate();
  WorkSession _session = WorkSession.session1;

  final _salesCtrl = TextEditingController(text: '0');
  final _expenseCtrl = TextEditingController(text: '0');
  final _actualCtrl = TextEditingController(); // kosong = belum setor (null)
  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<RecordsProvider>().loadData();
    });
  }

  @override
  void dispose() {
    _salesCtrl.dispose();
    _expenseCtrl.dispose();
    _actualCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  int _parseIntOrZero(String text) => int.tryParse(text.trim()) ?? 0;

  int? _parseNullableInt(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    return int.tryParse(t);
  }

  Future<void> _submitNew(RecordsProvider prov) async {
    final cartId =
        _selectedCartId ??
        (prov.carts.where((c) => c.isActive).isNotEmpty
            ? prov.carts.firstWhere((c) => c.isActive).id
            : null);
    if (cartId == null) {
      _snack('Pilih gerobak aktif terlebih dahulu', error: true);
      return;
    }
    final sales = int.tryParse(_salesCtrl.text.trim());
    final expense = int.tryParse(_expenseCtrl.text.trim());
    if (sales == null || sales < 0 || expense == null || expense < 0) {
      _snack(
        'Penjualan dan pengeluaran harus bilangan bulat >= 0',
        error: true,
      );
      return;
    }
    final actualRaw = _actualCtrl.text.trim();
    final int? actual = actualRaw.isEmpty ? null : int.tryParse(actualRaw);
    if (actualRaw.isNotEmpty && (actual == null || actual < 0)) {
      _snack(
        'Setoran aktual harus kosong atau bilangan bulat >= 0',
        error: true,
      );
      return;
    }

    final expected = sales - expense;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Simpan Catatan'),
        content: Text(
          'Tanggal: ${formatTanggalIndonesia(_businessDate)}\n'
          'Sesi: ${_session.fullLabel}\n'
          'Penjualan: ${formatRupiah(sales)}\n'
          'Pengeluaran: ${formatRupiah(expense)}\n'
          'Setoran Seharusnya: ${formatRupiah(expected)}\n'
          'Setoran Aktual: ${actual == null ? 'Belum setor (NULL)' : formatRupiah(actual)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await prov.createRecord(
        cartId: cartId,
        businessDate: _businessDate,
        session: _session,
        salesAmount: sales,
        expenseAmount: expense,
        actualDeposit: actual,
        notes: _notesCtrl.text,
      );
      _actualCtrl.clear();
      _notesCtrl.clear();
      _snack('Catatan keuangan berhasil disimpan');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Future<void> _showEditDialog(
    RecordsProvider prov,
    DailyRecordModel rec,
  ) async {
    final salesCtrl = TextEditingController(text: rec.salesAmount.toString());
    final expCtrl = TextEditingController(text: rec.expenseAmount.toString());
    final actCtrl = TextEditingController(
      text: rec.actualDeposit?.toString() ?? '',
    );
    final noteCtrl = TextEditingController(text: rec.notes);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Catatan & Input Setoran Aktual'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: salesCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Penjualan (Rp)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: expCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pengeluaran (Rp)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: actCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Setoran Aktual (kosong = belum setor)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Catatan'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan Perubahan'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final sales = int.parse(salesCtrl.text.trim());
      final exp = int.parse(expCtrl.text.trim());
      final act = actCtrl.text.trim().isEmpty
          ? null
          : int.parse(actCtrl.text.trim());
      await prov.updateRecord(
        existing: rec,
        salesAmount: sales,
        expenseAmount: exp,
        actualDeposit: act,
        notes: noteCtrl.text,
      );
      _snack('Catatan berhasil diperbarui');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Future<void> _confirmVoid(RecordsProvider prov, DailyRecordModel rec) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Catatan (Soft Delete)?'),
        content: Text(
          'Catatan tanggal ${formatTanggalIndonesia(rec.businessDate)} (${rec.session.shortLabel}) '
          'akan dibatalkan dan tercatat di audit log.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.redWarning,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await prov.voidRecord(rec);
        _snack('Catatan dibatalkan dan masuk audit log');
      } catch (e) {
        _snack(e.toString(), error: true);
      }
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? AppColors.redWarning : AppColors.greenSuccess,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<RecordsProvider>();
    final activeCarts = prov.carts.where((c) => c.isActive).toList();
    if (_selectedCartId == null && activeCarts.isNotEmpty) {
      _selectedCartId = activeCarts.first.id;
    }
    final cartMap = {for (final c in prov.carts) c.id: c.cartName};

    final previewSales = _parseIntOrZero(_salesCtrl.text);
    final previewExpense = _parseIntOrZero(_expenseCtrl.text);
    final previewExpected = previewSales - previewExpense;
    final previewActual = _parseNullableInt(_actualCtrl.text);
    final previewDiff = previewActual == null
        ? null
        : previewActual - previewExpected;

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Input & Riwayat Setoran'),
              Tab(text: 'Audit Log'),
            ],
          ),
          if (prov.loading) const LinearProgressIndicator(),
          Expanded(
            child: TabBarView(
              children: [
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (prov.error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ErrorStateView(
                          message: prov.error!,
                          onRetry: prov.loadData,
                        ),
                      ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Form Transaksi & Setoran Harian',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                SizedBox(
                                  width: 280,
                                  child: DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    initialValue:
                                        activeCarts.any(
                                          (c) => c.id == _selectedCartId,
                                        )
                                        ? _selectedCartId
                                        : null,
                                    decoration: const InputDecoration(
                                      labelText: 'Gerobak',
                                    ),
                                    items: activeCarts
                                        .map(
                                          (c) => DropdownMenuItem(
                                            value: c.id,
                                            child: Text(
                                              '${c.cartCode} - ${c.cartName}',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) =>
                                        setState(() => _selectedCartId = v),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final dt = await showDatePicker(
                                      context: context,
                                      initialDate:
                                          DateTime.tryParse(_businessDate) ??
                                          DateTime.now(),
                                      firstDate: DateTime(2024),
                                      lastDate: DateTime(2030),
                                    );
                                    if (dt != null) {
                                      setState(
                                        () => _businessDate = dt
                                            .toIso8601String()
                                            .substring(0, 10),
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.calendar_today,
                                    size: 18,
                                  ),
                                  label: Text(
                                    formatTanggalIndonesia(_businessDate),
                                  ),
                                ),
                                SegmentedButton<WorkSession>(
                                  segments: const [
                                    ButtonSegment(
                                      value: WorkSession.session1,
                                      label: Text('Sesi 1 (08–14)'),
                                    ),
                                    ButtonSegment(
                                      value: WorkSession.session2,
                                      label: Text('Sesi 2 (14–20)'),
                                    ),
                                  ],
                                  selected: {_session},
                                  onSelectionChanged: (s) =>
                                      setState(() => _session = s.first),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                SizedBox(
                                  width: 200,
                                  child: TextField(
                                    controller: _salesCtrl,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                      labelText: 'Penjualan (Rp)',
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 200,
                                  child: TextField(
                                    controller: _expenseCtrl,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                      labelText: 'Pengeluaran (Rp)',
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 230,
                                  child: TextField(
                                    controller: _actualCtrl,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Setoran Aktual (kosong = belum)',
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 240,
                                  child: TextField(
                                    controller: _notesCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Catatan',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.backgroundLight,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                              ),
                              child: Text(
                                'Kalkulasi Otomatis → Setoran Seharusnya: ${formatRupiah(previewExpected)} | '
                                'Selisih: ${previewDiff == null ? 'Belum setor' : formatRupiah(previewDiff)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => _submitNew(prov),
                              icon: const Icon(Icons.save),
                              label: const Text('Simpan Catatan Harian'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Riwayat Catatan Harian (${prov.records.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (prov.records.isEmpty)
                      const EmptyStateView(
                        title: 'Belum Ada Catatan',
                        message: 'Tambahkan catatan transaksi pertama di atas.',
                      )
                    else
                      ...prov.records.map(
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
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        StatusBadge.deposit(r.depositStatus),
                                        StatusBadge.reconciliation(
                                          r.reconciliationStatus,
                                        ),
                                        if (r.isLate)
                                          StatusBadge.lateIndicator(),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Penjualan: ${formatRupiah(r.salesAmount)} | '
                                  'Pengeluaran: ${formatRupiah(r.expenseAmount)} | '
                                  'Seharusnya: ${formatRupiah(r.expectedDeposit)} | '
                                  'Aktual: ${r.actualDeposit == null ? 'Belum setor' : formatRupiah(r.actualDeposit!)} | '
                                  'Selisih: ${r.differenceAmount == null ? '-' : formatRupiah(r.differenceAmount!)}',
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _showEditDialog(prov, r),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Ubah / Input Setoran'),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.redWarning,
                                      ),
                                      onPressed: () => _confirmVoid(prov, r),
                                      icon: const Icon(
                                        Icons.cancel_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Batalkan'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                // Audit Log Tab
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (prov.auditLogs.isEmpty)
                      const EmptyStateView(
                        title: 'Belum Ada Audit Log',
                        message: 'Semua perubahan dan pembatalan transaksi akan tercatat di sini.',
                      )
                    else
                      ...prov.auditLogs.map(
                        (a) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.history),
                            title: Text(
                              '${a.action.toUpperCase()} • ${a.entityType} (${a.source})',
                            ),
                            subtitle: Text('${a.createdAt}\nID: ${a.entityId}'),
                            isThreeLine: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
