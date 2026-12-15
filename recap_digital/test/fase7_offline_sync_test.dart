import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recap_digital/local/local_store_memory.dart';
import 'package:recap_digital/local/local_store_web.dart';
import 'package:recap_digital/providers/auth_provider.dart';
import 'package:recap_digital/providers/management_provider.dart';
import 'package:recap_digital/providers/records_provider.dart';
import 'package:recap_digital/services/backup_service.dart';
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

  test('WebLocalStore: edit nama gerobak dan tambah gerobak baru tetap persisten setelah restart', () async {
    SharedPreferences.setMockInitialValues({});

    // Sesi 1: edit GRB-01 dan tambah GRB-04
    final store1 = WebLocalStore();
    final auth1 = AuthProvider();
    await auth1.init();
    final mgmt1 = ManagementProvider(auth: auth1, localStore: store1);
    await mgmt1.loadAll();

    await mgmt1.updateCart(
      'cart-01',
      cartCode: 'GRB-01',
      cartName: 'Gerobak Pusat Baru',
      description: 'Lokasi Baru',
    );
    await mgmt1.addCart(
      cartCode: 'GRB-04',
      cartName: 'Gerobak Kampus',
      description: 'Depan Gerbang',
    );

    // Sesi 2: instance store & provider baru (simulasi keluar & masuk lagi)
    final store2 = WebLocalStore();
    final auth2 = AuthProvider();
    await auth2.init();
    final mgmt2 = ManagementProvider(auth: auth2, localStore: store2);
    await mgmt2.loadAll();

    expect(mgmt2.carts.length, 4);
    expect(
      mgmt2.carts.firstWhere((c) => c.id == 'cart-01').cartName,
      'Gerobak Pusat Baru',
    );
    expect(
      mgmt2.carts.any(
        (c) => c.cartCode == 'GRB-04' && c.cartName == 'Gerobak Kampus',
      ),
      isTrue,
    );

    // Uji Ekspor & Impor Backup JSON antar perangkat
    final backupJson = await BackupService.buildBackupJson(store2);
    final phoneStore = MemoryLocalStore();
    final summary = await BackupService.importBackupJson(
      phoneStore,
      backupJson,
    );
    expect(summary.cartsCount, 4);

    final phoneCarts = await phoneStore.getCarts();
    expect(
      phoneCarts.firstWhere((c) => c.id == 'cart-01').cartName,
      'Gerobak Pusat Baru',
    );
  });
}
