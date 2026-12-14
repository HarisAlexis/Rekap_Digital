import 'package:flutter_test/flutter_test.dart';

import 'package:recap_digital/local/local_store_memory.dart';
import 'package:recap_digital/providers/auth_provider.dart';
import 'package:recap_digital/providers/records_provider.dart';
import 'package:recap_digital/utils/formatters.dart';

void main() {
  test('Transaksi, Setoran NULL, Duplikasi & Void Offline Lokal', () async {
    final store = MemoryLocalStore();
    final auth = AuthProvider();
    await auth.init();

    final prov = RecordsProvider(auth: auth, localStore: store);
    await prov.loadData();

    await prov.createRecord(
      cartId: 'cart-01',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 500000,
      expenseAmount: 50000,
      actualDeposit: null,
    );

    expect(prov.records.length, 1);
    expect(prov.records.first.depositStatus, DepositStatus.belumSetor);
    expect(prov.records.first.actualDeposit, isNull);
    expect(prov.auditLogs.length, 1);

    // Duplikasi slot ditolak
    expect(
      () => prov.createRecord(
        cartId: 'cart-01',
        businessDate: '2026-12-14',
        session: WorkSession.session1,
        salesAmount: 600000,
        expenseAmount: 50000,
      ),
      throwsStateError,
    );

    // Update dengan setoran aktual
    await prov.updateRecord(
      existing: prov.records.first,
      salesAmount: 500000,
      expenseAmount: 50000,
      actualDeposit: 455000,
    );
    expect(prov.records.first.differenceAmount, 5000);
    expect(prov.records.first.reconciliationStatus, ReconciliationStatus.lebih);

    // Void (soft delete)
    await prov.voidRecord(prov.records.first);
    expect(prov.records, isEmpty);
    expect(prov.auditLogs.length, 3);
  });
}
