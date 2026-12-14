import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/cart_model.dart';
import '../providers/management_provider.dart';
import '../providers/records_provider.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

class CartVendorManagementScreen extends StatefulWidget {
  const CartVendorManagementScreen({super.key});

  @override
  State<CartVendorManagementScreen> createState() =>
      _CartVendorManagementScreenState();
}

class _CartVendorManagementScreenState
    extends State<CartVendorManagementScreen> {
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ManagementProvider>().loadAll();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mgmt = context.watch<ManagementProvider>();
    final query = _search.trim().toLowerCase();

    final filteredCarts = mgmt.carts.where((c) {
      if (query.isEmpty) return true;
      return c.cartCode.toLowerCase().contains(query) ||
          c.cartName.toLowerCase().contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Cari kode atau nama gerobak...',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: mgmt.loading ? null : mgmt.loadAll,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        if (mgmt.loading) const LinearProgressIndicator(),
        Expanded(
          child: mgmt.error != null
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: ErrorStateView(
                    message: mgmt.error!,
                    onRetry: mgmt.loadAll,
                  ),
                )
              : _CartsTab(
                  carts: filteredCarts,
                  onAdd: () => _showCartDialog(context, mgmt),
                  onEdit: (c) => _showCartDialog(context, mgmt, cart: c),
                  onToggle: (c) async {
                    final recordsProv = context.read<RecordsProvider>();
                    await mgmt.updateCart(c.id, isActive: !c.isActive);
                    await recordsProv.loadData();
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _showCartDialog(
    BuildContext context,
    ManagementProvider mgmt, {
    CartModel? cart,
  }) async {
    final codeCtrl = TextEditingController(text: cart?.cartCode ?? '');
    final nameCtrl = TextEditingController(text: cart?.cartName ?? '');
    final descCtrl = TextEditingController(text: cart?.description ?? '');
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(cart == null ? 'Tambah Gerobak' : 'Edit Gerobak'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: codeCtrl,
                decoration: const InputDecoration(labelText: 'Kode Gerobak'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Gerobak'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Keterangan'),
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
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final recordsProv = context.mounted
          ? context.read<RecordsProvider>()
          : null;
      if (cart == null) {
        await mgmt.addCart(
          cartCode: codeCtrl.text.trim(),
          cartName: nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
        );
      } else {
        await mgmt.updateCart(
          cart.id,
          cartCode: codeCtrl.text.trim(),
          cartName: nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
        );
      }
      await recordsProv?.loadData();
    }
  }
}

class _CartsTab extends StatelessWidget {
  const _CartsTab({
    required this.carts,
    required this.onAdd,
    required this.onEdit,
    required this.onToggle,
  });

  final List<CartModel> carts;
  final VoidCallback onAdd;
  final ValueChanged<CartModel> onEdit;
  final ValueChanged<CartModel> onToggle;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Tambah Gerobak'),
          ),
        ),
        const SizedBox(height: 12),
        if (carts.isEmpty)
          const EmptyStateView(
            title: 'Belum Ada Gerobak',
            message: 'Tambahkan gerobak pertama atau sesuaikan kata kunci pencarian.',
          )
        else
          ...carts.map(
            (c) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  '${c.cartCode} • ${c.cartName}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(c.description.isEmpty ? '-' : c.description),
                trailing: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(
                      label: c.isActive ? 'Aktif' : 'Nonaktif',
                      color: c.isActive
                          ? AppColors.greenSuccess
                          : AppColors.textSecondary,
                      icon: c.isActive ? Icons.check_circle : Icons.block,
                    ),
                    IconButton(
                      tooltip: 'Edit gerobak',
                      onPressed: () => onEdit(c),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    Switch(value: c.isActive, onChanged: (_) => onToggle(c)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
