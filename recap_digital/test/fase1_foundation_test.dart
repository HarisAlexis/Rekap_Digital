import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:recap_digital/app/pentol_asik_app.dart';
import 'package:recap_digital/local/local_store_memory.dart';
import 'package:recap_digital/models/daily_record_model.dart';
import 'package:recap_digital/utils/formatters.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  test('Format Rupiah integer & status setoran NULL berbeda dari Rp0', () {
    expect(formatRupiah(350000), 'Rp350.000');

    const belumSetor = DailyRecordModel(
      id: '1',
      cartId: 'c1',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 500000,
      expenseAmount: 50000,
      expectedDeposit: 450000,
      actualDeposit: null,
      differenceAmount: null,
    );
    expect(belumSetor.depositStatus, DepositStatus.belumSetor);
    expect(
      belumSetor.reconciliationStatus,
      ReconciliationStatus.belumDiperiksa,
    );

    const setorNol = DailyRecordModel(
      id: '2',
      cartId: 'c1',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 500000,
      expenseAmount: 50000,
      expectedDeposit: 450000,
      actualDeposit: 0,
      differenceAmount: -450000,
    );
    expect(setorNol.depositStatus, DepositStatus.sudahSetor);
    expect(setorNol.reconciliationStatus, ReconciliationStatus.kurang);
  });

  testWidgets('Aplikasi langsung terbuka ke Dashboard Offline tanpa login', (
    tester,
  ) async {
    await tester.pumpWidget(PentolAsikApp(localStore: MemoryLocalStore()));
    await tester.pumpAndSettle();

    expect(find.text('PENTOL ASIK DIGITAL'), findsOneWidget);
    expect(find.textContaining('Mode Offline Mandiri'), findsOneWidget);
    expect(find.text('Total Penjualan'), findsOneWidget);
  });
}
