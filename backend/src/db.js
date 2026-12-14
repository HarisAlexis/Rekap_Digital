const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');

/**
 * Mengembalikan waktu saat ini dalam zona Asia/Jakarta (+07:00) format ISO-8601.
 */
function nowJakartaIso(date = new Date()) {
  const jakartaMs = date.getTime() + 7 * 60 * 60 * 1000;
  const d = new Date(jakartaMs);
  const pad = (n, len = 2) => String(n).padStart(len, '0');
  const yyyy = d.getUTCFullYear();
  const mm = pad(d.getUTCMonth() + 1);
  const dd = pad(d.getUTCDate());
  const hh = pad(d.getUTCHours());
  const mi = pad(d.getUTCMinutes());
  const ss = pad(d.getUTCSeconds());
  const ms = pad(d.getUTCMilliseconds(), 3);
  return `${yyyy}-${mm}-${dd}T${hh}:${mi}:${ss}.${ms}+07:00`;
}

/**
 * Mengembalikan tanggal operasional hari ini (YYYY-MM-DD) dalam zona Asia/Jakarta.
 */
function todayJakartaDate(date = new Date()) {
  return nowJakartaIso(date).slice(0, 10);
}

/**
 * Inisialisasi dan migrasi SQLite pusat sesuai DATABASE.md.
 */
function initDatabase(dbPath) {
  if (dbPath !== ':memory:') {
    fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  }
  const db = new DatabaseSync(dbPath);
  db.exec('PRAGMA journal_mode = WAL;');
  db.exec('PRAGMA foreign_keys = ON;');
  db.exec('PRAGMA busy_timeout = 5000;');

  db.exec(`
    CREATE TABLE IF NOT EXISTS schema_migrations (
      version INTEGER PRIMARY KEY,
      name TEXT NOT NULL,
      applied_at TEXT NOT NULL
    );
  `);

  const applied = db
    .prepare('SELECT version FROM schema_migrations WHERE version = 1')
    .get();

  if (!applied) {
    db.exec('BEGIN IMMEDIATE;');
    try {
      db.exec(`
        CREATE TABLE users (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          username TEXT NOT NULL UNIQUE,
          password_hash TEXT NOT NULL,
          role TEXT NOT NULL CHECK(role IN ('admin', 'vendor')),
          is_active INTEGER NOT NULL DEFAULT 1,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        );

        CREATE TABLE carts (
          id TEXT PRIMARY KEY,
          cart_code TEXT NOT NULL UNIQUE,
          cart_name TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          is_active INTEGER NOT NULL DEFAULT 1,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        );

        CREATE TABLE vendor_cart_assignments (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL REFERENCES users(id),
          cart_id TEXT NOT NULL REFERENCES carts(id),
          valid_from TEXT NOT NULL,
          valid_until TEXT,
          is_active INTEGER NOT NULL DEFAULT 1,
          created_at TEXT NOT NULL
        );

        CREATE INDEX idx_assignments_user_active
          ON vendor_cart_assignments(user_id, is_active);
        CREATE INDEX idx_assignments_cart_active
          ON vendor_cart_assignments(cart_id, is_active);

        CREATE TABLE daily_records (
          id TEXT PRIMARY KEY,
          cart_id TEXT NOT NULL REFERENCES carts(id),
          business_date TEXT NOT NULL,
          session TEXT NOT NULL CHECK(session IN ('session_1', 'session_2')),
          sales_amount INTEGER NOT NULL DEFAULT 0 CHECK(sales_amount >= 0),
          expense_amount INTEGER NOT NULL DEFAULT 0 CHECK(expense_amount >= 0),
          expected_deposit INTEGER NOT NULL,
          actual_deposit INTEGER CHECK(actual_deposit IS NULL OR actual_deposit >= 0),
          difference_amount INTEGER,
          deposited_at TEXT,
          notes TEXT NOT NULL DEFAULT '',
          record_version INTEGER NOT NULL DEFAULT 1,
          created_by TEXT NOT NULL REFERENCES users(id),
          updated_by TEXT NOT NULL REFERENCES users(id),
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          is_void INTEGER NOT NULL DEFAULT 0
        );

        CREATE UNIQUE INDEX idx_daily_records_unique_active
          ON daily_records(cart_id, business_date, session)
          WHERE is_void = 0;
        CREATE INDEX idx_daily_records_date
          ON daily_records(business_date);
        CREATE INDEX idx_daily_records_cart_date
          ON daily_records(cart_id, business_date);

        CREATE TABLE audit_logs (
          id TEXT PRIMARY KEY,
          actor_user_id TEXT NOT NULL REFERENCES users(id),
          entity_type TEXT NOT NULL,
          entity_id TEXT NOT NULL,
          action TEXT NOT NULL,
          before_json TEXT,
          after_json TEXT,
          created_at TEXT NOT NULL,
          source TEXT NOT NULL DEFAULT 'online'
        );

        CREATE INDEX idx_audit_logs_entity
          ON audit_logs(entity_type, entity_id, created_at);

        CREATE TABLE sync_operations (
          id TEXT PRIMARY KEY,
          device_id TEXT NOT NULL,
          user_id TEXT NOT NULL REFERENCES users(id),
          operation_type TEXT NOT NULL,
          entity_id TEXT NOT NULL,
          payload_hash TEXT NOT NULL,
          status TEXT NOT NULL CHECK(status IN ('accepted', 'rejected', 'processed')),
          received_at TEXT NOT NULL,
          processed_at TEXT,
          response_json TEXT
        );

        CREATE INDEX idx_sync_ops_device
          ON sync_operations(device_id, received_at);
      `);

      db.prepare(
        'INSERT INTO schema_migrations (version, name, applied_at) VALUES (?, ?, ?)'
      ).run(1, 'initial_core_schema', nowJakartaIso());

      db.exec('COMMIT;');
    } catch (err) {
      db.exec('ROLLBACK;');
      throw err;
    }
  }

  return db;
}

module.exports = {
  initDatabase,
  nowJakartaIso,
  todayJakartaDate,
};
