import 'package:flutter_test/flutter_test.dart';

import 'package:recap_digital/models/daily_record_model.dart';
import 'package:recap_digital/services/report_service.dart';
import 'package:recap_digital/utils/formatters.dart';

void main() {
  test('Fase 6: Filter laporan harian, mingguan, bulanan, gerobak & sesi', () {
    const records = [
      DailyRecordModel(
        id: '1',
        cartId: 'c1',
        businessDate: '2026-12-14',
        session: WorkSession.session1,
        salesAmount: 500000,
        expenseAmount: 50000,
        expectedDeposit: 450000,
        actualDeposit: 450000,
        differenceAmount: 0,
      ),
      DailyRecordModel(
        id: '2',
        cartId: 'c2',
        businessDate: '2026-12-10',
        session: WorkSession.session2,
        salesAmount: 400000,
        expenseAmount: 20000,
        expectedDeposit: 380000,
        actualDeposit: 380000,
        differenceAmount: 0,
      ),
      DailyRecordModel(
        id: '3',
        cartId: 'c1',
        businessDate: '2026-12-01',
        session: WorkSession.session1,
        salesAmount: 300000,
        expenseAmount: 10000,
        expectedDeposit: 290000,
        actualDeposit: 290000,
        differenceAmount: 0,
      ),
    ];

    final harian = ReportService.filterRecords(
      records,
      period: ReportPeriod.harian,
      anchorDate: '2026-12-14',
    );
    expect(harian.length, 1);

    final mingguan = ReportService.filterRecords(
      records,
      period: ReportPeriod.mingguan,
      anchorDate: '2026-12-14',
    );
    expect(mingguan.length, 2);

    final bulananCart1 = ReportService.filterRecords(
      records,
      period: ReportPeriod.bulanan,
      anchorDate: '2026-12-14',
      cartId: 'c1',
    );
    expect(bulananCart1.length, 2);

    final session2Only = ReportService.filterRecords(
      records,
      period: ReportPeriod.bulanan,
      anchorDate: '2026-12-14',
      session: WorkSession.session2,
    );
    expect(session2Only.length, 1);
  });
}
