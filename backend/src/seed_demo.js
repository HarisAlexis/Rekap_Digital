const { hashPassword } = require('./auth');
const { nowJakartaIso, todayJakartaDate } = require('./db');

/**
 * Seed DATA DEMO terpisah dari database produksi.
 * Hanya dijalankan jika tabel users kosong dan diminta secara eksplisit.
 */
function seedDemoData(db) {
  const count = db.prepare('SELECT COUNT(*) AS cnt FROM users').get().cnt;
  if (count > 0) return;

  const now = nowJakartaIso();
  const today = todayJakartaDate();
  const yesterday = todayJakartaDate(new Date(Date.now() - 24 * 60 * 60 * 1000));

  const adminId = '11111111-1111-4111-8111-111111111111';
  const vendor1Id = '22222222-2222-4222-8222-222222222221';
  const vendor2Id = '22222222-2222-4222-8222-222222222222';

  const cart1Id = '33333333-3333-4333-8333-333333333331';
  const cart2Id = '33333333-3333-4333-8333-333333333332';
  const cart3Id = '33333333-3333-4333-8333-333333333333';

  db.exec('BEGIN IMMEDIATE;');
  try {
    const insertUser = db.prepare(
      `INSERT INTO users (id, name, username, password_hash, role, is_active, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, 1, ?, ?)`
    );
    insertUser.run(adminId, 'Admin Pentol Asik [DEMO]', 'admin', hashPassword('admin123'), 'admin', now, now);
    insertUser.run(vendor1Id, 'Budi Santoso [DEMO]', 'penjual1', hashPassword('penjual123'), 'vendor', now, now);
    insertUser.run(vendor2Id, 'Siti Aminah [DEMO]', 'penjual2', hashPassword('penjual123'), 'vendor', now, now);

    const insertCart = db.prepare(
      `INSERT INTO carts (id, cart_code, cart_name, description, is_active, created_at, updated_at)
       VALUES (?, ?, ?, ?, 1, ?, ?)`
    );
    insertCart.run(cart1Id, 'GRB-01', 'Gerobak Alun-Alun [DEMO]', 'Area Taman Alun-Alun', now, now);
    insertCart.run(cart2Id, 'GRB-02', 'Gerobak Stasiun [DEMO]', 'Pintu Selatan Stasiun', now, now);
    insertCart.run(cart3Id, 'GRB-03', 'Gerobak Pasar Baru [DEMO]', 'Depan Pasar Baru', now, now);

    const insertAssign = db.prepare(
      `INSERT INTO vendor_cart_assignments (id, user_id, cart_id, valid_from, valid_until, is_active, created_at)
       VALUES (?, ?, ?, ?, NULL, 1, ?)`
    );
    insertAssign.run('44444444-4444-4444-8444-444444444441', vendor1Id, cart1Id, yesterday, now);
    insertAssign.run('44444444-4444-4444-8444-444444444442', vendor2Id, cart2Id, yesterday, now);

    const insertRecord = db.prepare(
      `INSERT INTO daily_records (
         id, cart_id, business_date, session, sales_amount, expense_amount,
         expected_deposit, actual_deposit, difference_amount, deposited_at,
         notes, record_version, created_by, updated_by, created_at, updated_at, is_void
       ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, 0)`
    );

    // Kemarin: sesuai
    insertRecord.run(
      '55555555-5555-4555-8555-555555555551',
      cart1Id,
      yesterday,
      'session_1',
      650000,
      50000,
      600000,
      600000,
      0,
      `${yesterday}T13:50:00.000+07:00`,
      'Setoran sesuai [DEMO]',
      adminId,
      adminId,
      now,
      now
    );

    // Kemarin: kurang setor & terlambat
    insertRecord.run(
      '55555555-5555-4555-8555-555555555552',
      cart2Id,
      yesterday,
      'session_1',
      520000,
      40000,
      480000,
      475000,
      -5000,
      `${yesterday}T14:25:00.000+07:00`,
      'Kurang Rp5.000 [DEMO]',
      adminId,
      adminId,
      now,
      now
    );

    // Hari ini: belum setor (actual_deposit = NULL)
    insertRecord.run(
      '55555555-5555-4555-8555-555555555553',
      cart1Id,
      today,
      'session_1',
      700000,
      30000,
      670000,
      null,
      null,
      null,
      'Belum setor [DEMO]',
      adminId,
      adminId,
      now,
      now
    );

    db.exec('COMMIT;');
  } catch (err) {
    db.exec('ROLLBACK;');
    throw err;
  }
}

module.exports = { seedDemoData };

