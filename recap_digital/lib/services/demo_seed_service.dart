import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/user_model.dart';
import '../utils/formatters.dart';

/// DATA DEMO khusus Fase 1 (Fondasi & Desain) sebelum Backend API Fase 2-3 terhubung.
class DemoSeedService {
  DemoSeedService._();

  static const adminUser = UserModel(
    id: 'demo-admin-1',
    name: 'Admin Pentol Asik [DEMO]',
    username: 'admin',
    role: UserRole.admin,
  );

  static const vendorUser = UserModel(
    id: 'demo-vendor-1',
    name: 'Budi Santoso [DEMO]',
    username: 'penjual1',
    role: UserRole.vendor,
    assignedCartIds: ['demo-cart-1'],
  );

  static const List<CartModel> carts = [
    CartModel(
      id: 'demo-cart-1',
      cartCode: 'GRB-01',
      cartName: 'Gerobak Alun-Alun [DEMO]',
      description: 'Area Taman Alun-Alun',
    ),
    CartModel(
      id: 'demo-cart-2',
      cartCode: 'GRB-02',
      cartName: 'Gerobak Stasiun [DEMO]',
      description: 'Pintu Selatan Stasiun',
    ),
    CartModel(
      id: 'demo-cart-3',
      cartCode: 'GRB-03',
      cartName: 'Gerobak Pasar Baru [DEMO]',
      description: 'Depan Pasar Baru',
    ),
  ];

  static List<DailyRecordModel> get dailyRecords {
    final today = todayJakartaDate();
    return [
      DailyRecordModel(
        id: 'demo-rec-1',
        cartId: 'demo-cart-1',
        businessDate: today,
        session: WorkSession.session1,
        salesAmount: 650000,
        expenseAmount: 50000,
        expectedDeposit: 600000,
        actualDeposit: 600000,
        differenceAmount: 0,
        depositedAt: '${today}T13:50:00+07:00',
        notes: 'Setoran sesuai [DEMO]',
      ),
      DailyRecordModel(
        id: 'demo-rec-2',
        cartId: 'demo-cart-2',
        businessDate: today,
        session: WorkSession.session1,
        salesAmount: 520000,
        expenseAmount: 40000,
        expectedDeposit: 480000,
        actualDeposit: 475000,
        differenceAmount: -5000,
        depositedAt: '${today}T14:20:00+07:00',
        notes: 'Kurang Rp5.000 [DEMO]',
        isLate: true,
      ),
      DailyRecordModel(
        id: 'demo-rec-3',
        cartId: 'demo-cart-3',
        businessDate: today,
        session: WorkSession.session2,
        salesAmount: 400000,
        expenseAmount: 30000,
        expectedDeposit: 370000,
        actualDeposit: null, // Belum setor, bukan Rp0
        differenceAmount: null,
        notes: 'Sesi sore berjalan [DEMO]',
      ),
    ];
  }
}
