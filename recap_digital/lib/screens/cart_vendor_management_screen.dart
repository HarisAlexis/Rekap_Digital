import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_theme.dart';
import '../models/cart_model.dart';
import '../models/user_model.dart';
import '../providers/management_provider.dart';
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

    final filteredVendors = mgmt.vendors.where((v) {
      if (query.isEmpty) return true;
      return v.name.toLowerCase().contains(query) ||
          v.username.toLowerCase().contains(query);
    }).toList();

    final cartMap = {for (final c in mgmt.carts) c.id: c};

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Cari kode/nama gerobak atau nama penjual...',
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
          const TabBar(
            tabs: [
              Tab(text: 'Gerobak'),
              Tab(text: 'Penjual & Penugasan'),
            ],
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
                : TabBarView(
                    children: [
                      _CartsTab(
                        carts: filteredCarts,
                        onAdd: () => _showCartDialog(context, mgmt),
                        onEdit: (c) => _showCartDialog(context, mgmt, cart: c),
                        onToggle: (c) =>
                            mgmt.updateCart(c.id, isActive: !c.isActive),
                      ),
                      _VendorsTab(
                        vendors: filteredVendors,
                        carts: mgmt.carts,
                        cartMap: cartMap,
                        mgmt: mgmt,
                        onAddVendor: () => _showAddVendorDialog(context, mgmt),
                        onAssign: (v) => _showAssignDialog(context, mgmt, v),
                      ),
                    ],
                  ),
          ),
        ],
      ),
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
    }
  }

  Future<void> _showAddVendorDialog(
    BuildContext context,
    ManagementProvider mgmt,
  ) async {
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Akun Penjual'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: userCtrl,
                decoration: const InputDecoration(labelText: 'Username Login'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Kata Sandi'),
                validator: (v) =>
                    (v == null || v.length < 4) ? 'Minimal 4 karakter' : null,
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
      await mgmt.addVendor(
        name: nameCtrl.text.trim(),
        username: userCtrl.text.trim(),
        password: passCtrl.text,
      );
    }
  }

  Future<void> _showAssignDialog(
    BuildContext context,
    ManagementProvider mgmt,
    UserModel vendor,
  ) async {
    final activeCarts = mgmt.carts.where((c) => c.isActive).toList();
    if (activeCarts.isEmpty) return;
    String selectedCartId = activeCarts.first.id;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Tugaskan Gerobak ke ${vendor.name}'),
          content: DropdownButtonFormField<String>(
            initialValue: selectedCartId,
            items: activeCarts
                .map(
                  (c) => DropdownMenuItem(
                    value: c.id,
                    child: Text('${c.cartCode} - ${c.cartName}'),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => selectedCartId = v);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tugaskan'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await mgmt.assignCart(userId: vendor.id, cartId: selectedCartId);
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

class _VendorsTab extends StatelessWidget {
  const _VendorsTab({
    required this.vendors,
    required this.carts,
    required this.cartMap,
    required this.mgmt,
    required this.onAddVendor,
    required this.onAssign,
  });

  final List<UserModel> vendors;
  final List<CartModel> carts;
  final Map<String, CartModel> cartMap;
  final ManagementProvider mgmt;
  final VoidCallback onAddVendor;
  final ValueChanged<UserModel> onAssign;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: onAddVendor,
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Tambah Penjual'),
          ),
        ),
        const SizedBox(height: 12),
        if (vendors.isEmpty)
          const EmptyStateView(
            title: 'Belum Ada Penjual',
            message: 'Tambahkan akun penjual untuk mulai menugaskan gerobak.',
          )
        else
          ...vendors.map((v) {
            final myAssignments = mgmt.assignments
                .where((a) => a.userId == v.id)
                .toList();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${v.name} (@${v.username})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 4),
                              StatusBadge(
                                label: v.isActive ? 'Aktif' : 'Nonaktif',
                                color: v.isActive
                                    ? AppColors.greenSuccess
                                    : AppColors.textSecondary,
                                icon: v.isActive
                                    ? Icons.check_circle
                                    : Icons.block,
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => onAssign(v),
                          icon: const Icon(Icons.add_link),
                          label: const Text('Tugaskan'),
                        ),
                        Switch(
                          value: v.isActive,
                          onChanged: (_) => mgmt.toggleVendorActive(v),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (myAssignments.isEmpty)
                      const Text(
                        'Belum ada riwayat penugasan gerobak.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      ...myAssignments.map((a) {
                        final cartName =
                            cartMap[a.cartId]?.cartName ?? a.cartId;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(cartName),
                          subtitle: Text(
                            a.isActive
                                ? 'Aktif sejak ${a.validFrom}'
                                : 'Riwayat: ${a.validFrom} s/d ${a.validUntil ?? '-'}',
                          ),
                          trailing: a.isActive
                              ? TextButton(
                                  onPressed: () =>
                                      mgmt.deactivateAssignment(a.id),
                                  child: const Text('Akhiri'),
                                )
                              : const Text(
                                  'Selesai',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                        );
                      }),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
