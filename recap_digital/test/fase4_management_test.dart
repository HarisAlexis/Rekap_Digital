import 'package:flutter_test/flutter_test.dart';

import 'package:recap_digital/local/local_store_memory.dart';
import 'package:recap_digital/models/user_model.dart';
import 'package:recap_digital/providers/auth_provider.dart';
import 'package:recap_digital/providers/management_provider.dart';

void main() {
  test('Manajemen Gerobak, Penjual & Penugasan Offline Lokal', () async {
    final store = MemoryLocalStore();
    final auth = AuthProvider();
    await auth.init();

    final mgmt = ManagementProvider(auth: auth, localStore: store);
    await mgmt.loadAll();
    expect(mgmt.carts.length, 3);

    await mgmt.addCart(cartCode: 'GRB-04', cartName: 'Gerobak Kampus');
    expect(mgmt.carts.length, 4);

    await mgmt.assignCart(
      userId: mgmt.vendors.first.id,
      cartId: mgmt.carts.last.id,
    );
    expect(mgmt.assignments.length, 3);

    await mgmt.deactivateAssignment(mgmt.assignments.last.id);
    expect(mgmt.assignments.last.isActive, isFalse);

    // Mode penjual ditolak oleh guard admin
    auth.switchToVendor(
      const UserModel(
        id: 'vendor-01',
        name: 'Budi',
        username: 'penjual1',
        role: UserRole.vendor,
        assignedCartIds: ['cart-01'],
      ),
      ['cart-01'],
    );
    expect(
      () => mgmt.addCart(cartCode: 'GRB-99', cartName: 'Ilegal'),
      throwsStateError,
    );
  });
}
