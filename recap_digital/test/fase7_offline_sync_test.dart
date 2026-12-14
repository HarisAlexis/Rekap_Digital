import 'package:flutter_test/flutter_test.dart';

import 'package:recap_digital/local/local_store_memory.dart';
import 'package:recap_digital/providers/auth_provider.dart';
import 'package:recap_digital/providers/records_provider.dart';
import 'package:recap_digital/utils/formatters.dart';

void main() {
  test('Persistensi Offline Lokal: data tetap ada setelah instance provider baru dibuka', () async {
    final store = MemoryLocalStore();
    final auth1 = AuthProvider();
    await auth1.init();

    final prov1 = RecordsProvider(auth: auth1, localStore: store);
    await prov1.loadData();
    await prov1.createRecord(
      cartId: 'cart-01',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 650000,
      expenseAmount: 50000,
      actualDeposit: 600000,
    );

    // Simulasi aplikasi ditutup & dibuka kembali
    final auth2 = AuthProvider();
    await auth2.init();
    final prov2 = RecordsProvider(auth: auth2, localStore: store);
    await prov2.loadData();

    expect(prov2.records.length, 1);
    expect(prov2.records.first.actualDeposit, 600000);
  });
}
