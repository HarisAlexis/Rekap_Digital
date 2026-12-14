import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/daily_record_model.dart';
import '../providers/records_provider.dart';
import '../utils/formatters.dart';
import '../widgets/record_detail_card.dart';
import '../widgets/state_views.dart';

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
  final _actualCtrl = TextEditingController();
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
    final activeCarts = prov.carts.where((c) => c.isActive).toList();
    final cartId =
        _selectedCartId ??
        (activeCarts.isNotEmpty ? activeCarts.first.id : null);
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
    final notesText = _notesCtrl.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Simpan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _confirmRow('Tanggal', formatTanggalIndonesia(_businessDate)),
            _confirmRow('Sesi', _session.fullLabel),
            _confirmRow('Penjualan', formatRupiah(sales)),
            _confirmRow('Pengeluaran', formatRupiah(expense)),
            _confirmRow('Seharusnya', formatRupiah(expected)),
            _confirmRow(
              'Setoran Aktual',
              actual == null ? 'Belum setor' : formatRupiah(actual),
            ),
            if (notesText.isNotEmpty) _confirmRow('Catatan', notesText),
          ],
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
        notes: notesText,
      );
      _salesCtrl.text = '0';
      _expenseCtrl.text = '0';
      _actualCtrl.clear();
      _notesCtrl.clear();
      setState(() {});
      _snack('Catatan harian berhasil disimpan');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Widget _confirmRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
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
        title: const Text('Ubah Data & Setoran'),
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
                maxLines: 2,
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
            child: const Text('Simpan'),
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
      _snack('Perubahan berhasil disimpan');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Future<void> _confirmVoid(RecordsProvider prov, DailyRecordModel rec) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Catatan?'),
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
        _snack('Catatan dibatalkan');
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
              Tab(text: 'Input & Riwayat'),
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
                              'Input Transaksi Harian',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 14),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final fieldWidth = constraints.maxWidth >= 600
                                    ? (constraints.maxWidth - 12) / 2
                                    : constraints.maxWidth;
                                return Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    SizedBox(
                                      width: fieldWidth,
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) =>
                                            setState(() => _selectedCartId = v),
                                      ),
                                    ),
                                    SizedBox(
                                      width: fieldWidth,
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size.fromHeight(
                                            44,
                                          ),
                                          alignment: Alignment.centerLeft,
                                        ),
                                        onPressed: () async {
                                          final dt = await showDatePicker(
                                            context: context,
                                            initialDate:
                                                DateTime.tryParse(
                                                  _businessDate,
                                                ) ??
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
                                          size: 17,
                                        ),
                                        label: Text(
                                          'Tanggal: ${formatTanggalIndonesia(_businessDate)}',
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: SegmentedButton<WorkSession>(
                                segments: const [
                                  ButtonSegment(
                                    value: WorkSession.session1,
                                    label: Text('Sesi 1 (08.00–14.00)'),
                                  ),
                                  ButtonSegment(
                                    value: WorkSession.session2,
                                    label: Text('Sesi 2 (14.00–20.00)'),
                                  ),
                                ],
                                selected: {_session},
                                onSelectionChanged: (s) =>
                                    setState(() => _session = s.first),
                              ),
                            ),
                            const SizedBox(height: 12),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final fieldWidth = constraints.maxWidth >= 600
                                    ? (constraints.maxWidth - 12) / 2
                                    : constraints.maxWidth;
                                return Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    SizedBox(
                                      width: fieldWidth,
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
                                      width: fieldWidth,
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
                                      width: fieldWidth,
                                      child: TextField(
                                        controller: _actualCtrl,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setState(() {}),
                                        decoration: const InputDecoration(
                                          labelText: 'Setoran Aktual (kosong = belum setor)',
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: fieldWidth,
                                      child: TextField(
                                        controller: _notesCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Catatan (opsional)',
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.navyPrimary.withValues(
                                  alpha: 0.06,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.borderLight,
                                ),
                              ),
                              child: Wrap(
                                spacing: 20,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    'Setoran Seharusnya: ${formatRupiah(previewExpected)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navyPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Selisih: ${previewDiff == null ? 'Belum setor' : formatRupiah(previewDiff)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.orangeAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                ),
                                onPressed: () => _submitNew(prov),
                                icon: const Icon(Icons.save_rounded),
                                label: const Text('Simpan Catatan Harian'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Riwayat Catatan (${prov.records.length})',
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
                        (r) => RecordDetailCard(
                          record: r,
                          cartName: cartMap[r.cartId] ?? r.cartId,
                          onEdit: () => _showEditDialog(prov, r),
                          onVoid: () => _confirmVoid(prov, r),
                        ),
                      ),
                  ],
                ),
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
                            leading: const Icon(
                              Icons.history_rounded,
                              color: AppColors.navyPrimary,
                            ),
                            title: Text(
                              '${a.action.toUpperCase()} • ${a.entityType}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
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
