const http = require('node:http');
const path = require('node:path');
const crypto = require('node:crypto');
const { URL } = require('node:url');
const { initDatabase, nowJakartaIso } = require('./db');
const { seedDemoData } = require('./seed_demo');
const { hashPassword, verifyPassword, signToken, verifyToken } = require('./auth');

const VALID_SESSIONS = new Set(['session_1', 'session_2']);
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function sendJson(res, statusCode, body) {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  });
  res.end(JSON.stringify(body));
}

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > 5 * 1024 * 1024) {
        reject(new Error('Payload terlalu besar'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      const raw = Buffer.concat(chunks).toString('utf8').trim();
      if (!raw) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch {
        reject(new Error('JSON tidak valid'));
      }
    });
    req.on('error', reject);
  });
}

function isNonNegativeInt(v) {
  return typeof v === 'number' && Number.isInteger(v) && v >= 0;
}

function computeIsLate(businessDate, session, depositedAt) {
  if (!depositedAt || !DATE_RE.test(businessDate)) return false;
  const cutoffTime = session === 'session_1' ? '14:00:00' : '20:00:00';
  const cutoffIso = `${businessDate}T${cutoffTime}.000+07:00`;
  const depMs = Date.parse(depositedAt);
  const cutoffMs = Date.parse(cutoffIso);
  if (Number.isNaN(depMs) || Number.isNaN(cutoffMs)) return false;
  return depMs > cutoffMs;
}

function decorateRecord(row) {
  if (!row) return null;
  const depositStatus = row.actual_deposit === null ? 'belum_setor' : 'sudah_setor';
  let reconciliationStatus = 'belum_diperiksa';
  if (row.actual_deposit !== null && row.difference_amount !== null) {
    if (row.difference_amount === 0) reconciliationStatus = 'sesuai';
    else if (row.difference_amount < 0) reconciliationStatus = 'kurang';
    else reconciliationStatus = 'lebih';
  }
  return {
    ...row,
    deposit_status: depositStatus,
    reconciliation_status: reconciliationStatus,
    is_late: computeIsLate(row.business_date, row.session, row.deposited_at),
  };
}

function writeAudit(db, actorUserId, entityType, entityId, action, beforeObj, afterObj, source = 'online') {
  db.prepare(
    `INSERT INTO audit_logs (id, actor_user_id, entity_type, entity_id, action, before_json, after_json, created_at, source)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`
  ).run(
    crypto.randomUUID(),
    actorUserId,
    entityType,
    entityId,
    action,
    beforeObj ? JSON.stringify(beforeObj) : null,
    afterObj ? JSON.stringify(afterObj) : null,
    nowJakartaIso(),
    source
  );
}

function getActiveAssignedCartIds(db, userId) {
  return db
    .prepare('SELECT cart_id FROM vendor_cart_assignments WHERE user_id = ? AND is_active = 1')
    .all(userId)
    .map((r) => r.cart_id);
}

function createAppServer(db) {
  function authenticate(req) {
    const authHeader = req.headers.authorization || '';
    if (!authHeader.startsWith('Bearer ')) return null;
    const token = authHeader.slice(7).trim();
    const decoded = verifyToken(token);
    if (!decoded || !decoded.userId) return null;
    const user = db
      .prepare('SELECT id, name, username, role, is_active FROM users WHERE id = ?')
      .get(decoded.userId);
    if (!user || user.is_active !== 1) return null;
    const assignedCartIds = user.role === 'vendor' ? getActiveAssignedCartIds(db, user.id) : [];
    return {
      id: user.id,
      name: user.name,
      username: user.username,
      role: user.role,
      isActive: user.is_active === 1,
      assignedCartIds,
    };
  }

  function applyDailyRecordMutation(user, op, source = 'online') {
    const {
      id: opId,
      deviceId = 'api',
      operationType,
      payload,
      baseVersion,
    } = op || {};

    if (!opId || typeof opId !== 'string') {
      return { status: 'rejected', reason: 'idempotency key (id) wajib diisi' };
    }
    const payloadHash = crypto.createHash('sha256').update(JSON.stringify(payload || {})).digest('hex');

    const existingOp = db.prepare('SELECT * FROM sync_operations WHERE id = ?').get(opId);
    if (existingOp) {
      if (existingOp.payload_hash !== payloadHash) {
        return {
          operationId: opId,
          status: 'rejected',
          reason: 'Idempotency key sama dengan payload berbeda',
        };
      }
      return {
        operationId: opId,
        status: 'already_synced',
        response: existingOp.response_json ? JSON.parse(existingOp.response_json) : null,
      };
    }

    const now = nowJakartaIso();
    const entityId = payload?.id || '';

    const recordSyncOp = (status, responseObj) => {
      db.prepare(
        `INSERT INTO sync_operations (id, device_id, user_id, operation_type, entity_id, payload_hash, status, received_at, processed_at, response_json)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
      ).run(
        opId,
        deviceId,
        user.id,
        operationType || 'unknown',
        entityId,
        payloadHash,
        status,
        now,
        nowJakartaIso(),
        JSON.stringify(responseObj)
      );
    };

    if (!['create', 'update', 'void'].includes(operationType)) {
      const resp = { operationId: opId, status: 'rejected', reason: 'operationType tidak valid' };
      recordSyncOp('rejected', resp);
      return resp;
    }

    if (!payload || typeof payload.id !== 'string' || !UUID_RE.test(payload.id)) {
      const resp = { operationId: opId, status: 'rejected', reason: 'payload.id harus UUID valid' };
      recordSyncOp('rejected', resp);
      return resp;
    }

    if (operationType === 'void') {
      const existing = db.prepare('SELECT * FROM daily_records WHERE id = ?').get(payload.id);
      if (!existing) {
        const resp = { operationId: opId, status: 'rejected', reason: 'Catatan tidak ditemukan' };
        recordSyncOp('rejected', resp);
        return resp;
      }
      if (typeof baseVersion === 'number' && existing.record_version !== baseVersion) {
        const resp = {
          operationId: opId,
          status: 'conflict',
          reason: `Konflik versi: server versi ${existing.record_version}, klien versi ${baseVersion}`,
          serverRecord: decorateRecord(existing),
        };
        recordSyncOp('rejected', resp);
        return resp;
      }
      const nextVersion = existing.record_version + 1;
      db.prepare(
        'UPDATE daily_records SET is_void = 1, record_version = ?, updated_by = ?, updated_at = ? WHERE id = ?'
      ).run(nextVersion, user.id, now, existing.id);
      const after = db.prepare('SELECT * FROM daily_records WHERE id = ?').get(existing.id);
      writeAudit(db, user.id, 'daily_records', existing.id, 'void', existing, after, source);
      const resp = { operationId: opId, status: 'synced', serverRecord: decorateRecord(after) };
      recordSyncOp('processed', resp);
      return resp;
    }

    // Validasi create / update
    if (!payload.cart_id || typeof payload.cart_id !== 'string') {
      const resp = { operationId: opId, status: 'rejected', reason: 'cart_id wajib diisi' };
      recordSyncOp('rejected', resp);
      return resp;
    }
    const cart = db.prepare('SELECT id FROM carts WHERE id = ? AND is_active = 1').get(payload.cart_id);
    if (!cart) {
      const resp = { operationId: opId, status: 'rejected', reason: 'Gerobak tidak ditemukan atau nonaktif' };
      recordSyncOp('rejected', resp);
      return resp;
    }
    if (!payload.business_date || !DATE_RE.test(payload.business_date)) {
      const resp = { operationId: opId, status: 'rejected', reason: 'business_date harus YYYY-MM-DD' };
      recordSyncOp('rejected', resp);
      return resp;
    }
    if (!payload.session || !VALID_SESSIONS.has(payload.session)) {
      const resp = { operationId: opId, status: 'rejected', reason: 'session harus session_1 atau session_2' };
      recordSyncOp('rejected', resp);
      return resp;
    }
    if (!isNonNegativeInt(payload.sales_amount) || !isNonNegativeInt(payload.expense_amount)) {
      const resp = { operationId: opId, status: 'rejected', reason: 'sales_amount dan expense_amount harus integer >= 0' };
      recordSyncOp('rejected', resp);
      return resp;
    }
    const actualDeposit = payload.actual_deposit === undefined ? null : payload.actual_deposit;
    if (actualDeposit !== null && !isNonNegativeInt(actualDeposit)) {
      const resp = { operationId: opId, status: 'rejected', reason: 'actual_deposit harus null atau integer >= 0' };
      recordSyncOp('rejected', resp);
      return resp;
    }

    // Hitung ulang di backend (tidak mempercayai angka turunan klien)
    const expectedDeposit = payload.sales_amount - payload.expense_amount;
    const differenceAmount = actualDeposit === null ? null : actualDeposit - expectedDeposit;
    const depositedAt = actualDeposit === null ? null : (payload.deposited_at || now);
    const notes = typeof payload.notes === 'string' ? payload.notes.trim() : '';

    if (operationType === 'create') {
      const existingById = db.prepare('SELECT * FROM daily_records WHERE id = ?').get(payload.id);
      if (existingById) {
        const resp = { operationId: opId, status: 'already_synced', serverRecord: decorateRecord(existingById) };
        recordSyncOp('processed', resp);
        return resp;
      }
      const duplicateSlot = db
        .prepare('SELECT * FROM daily_records WHERE cart_id = ? AND business_date = ? AND session = ? AND is_void = 0')
        .get(payload.cart_id, payload.business_date, payload.session);
      if (duplicateSlot) {
        const resp = {
          operationId: opId,
          status: 'conflict',
          reason: `Catatan ganda ditolak: gerobak pada ${payload.business_date} (${payload.session}) sudah tercatat.`,
          serverRecord: decorateRecord(duplicateSlot),
        };
        recordSyncOp('rejected', resp);
        return resp;
      }

      db.prepare(
        `INSERT INTO daily_records (
           id, cart_id, business_date, session, sales_amount, expense_amount,
           expected_deposit, actual_deposit, difference_amount, deposited_at,
           notes, record_version, created_by, updated_by, created_at, updated_at, is_void
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, 0)`
      ).run(
        payload.id,
        payload.cart_id,
        payload.business_date,
        payload.session,
        payload.sales_amount,
        payload.expense_amount,
        expectedDeposit,
        actualDeposit,
        differenceAmount,
        depositedAt,
        notes,
        user.id,
        user.id,
        payload.created_at || now,
        now
      );

      const inserted = db.prepare('SELECT * FROM daily_records WHERE id = ?').get(payload.id);
      writeAudit(db, user.id, 'daily_records', payload.id, 'create', null, inserted, source);
      const resp = { operationId: opId, status: 'synced', serverRecord: decorateRecord(inserted) };
      recordSyncOp('processed', resp);
      return resp;
    }

    // operationType === 'update'
    const existing = db.prepare('SELECT * FROM daily_records WHERE id = ? AND is_void = 0').get(payload.id);
    if (!existing) {
      const resp = { operationId: opId, status: 'rejected', reason: 'Catatan aktif tidak ditemukan' };
      recordSyncOp('rejected', resp);
      return resp;
    }
    if (typeof baseVersion !== 'number' || existing.record_version !== baseVersion) {
      const resp = {
        operationId: opId,
        status: 'conflict',
        reason: `Konflik versi: server versi ${existing.record_version}, klien versi ${baseVersion ?? '?'}`,
        serverRecord: decorateRecord(existing),
      };
      recordSyncOp('rejected', resp);
      return resp;
    }

    const nextVersion = existing.record_version + 1;
    db.prepare(
      `UPDATE daily_records
       SET cart_id = ?, business_date = ?, session = ?, sales_amount = ?, expense_amount = ?,
           expected_deposit = ?, actual_deposit = ?, difference_amount = ?, deposited_at = ?,
           notes = ?, record_version = ?, updated_by = ?, updated_at = ?
       WHERE id = ?`
    ).run(
      payload.cart_id,
      payload.business_date,
      payload.session,
      payload.sales_amount,
      payload.expense_amount,
      expectedDeposit,
      actualDeposit,
      differenceAmount,
      depositedAt,
      notes,
      nextVersion,
      user.id,
      now,
      existing.id
    );

    const updated = db.prepare('SELECT * FROM daily_records WHERE id = ?').get(existing.id);
    writeAudit(db, user.id, 'daily_records', existing.id, 'update', existing, updated, source);
    const resp = { operationId: opId, status: 'synced', serverRecord: decorateRecord(updated) };
    recordSyncOp('processed', resp);
    return resp;
  }

  return http.createServer(async (req, res) => {
    if (req.method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Headers': 'Content-Type, Authorization',
        'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
      });
      res.end();
      return;
    }

    const url = new URL(req.url, 'http://localhost');
    const pathname = url.pathname;

    try {
      if (req.method === 'GET' && pathname === '/api/health') {
        return sendJson(res, 200, { ok: true, serverTime: nowJakartaIso(), timezone: 'Asia/Jakarta' });
      }

      if (req.method === 'POST' && pathname === '/api/auth/login') {
        const body = await readJsonBody(req);
        const username = typeof body.username === 'string' ? body.username.trim() : '';
        const password = typeof body.password === 'string' ? body.password : '';
        if (!username || !password) {
          return sendJson(res, 400, { error: 'Nama pengguna dan kata sandi wajib diisi' });
        }
        const user = db.prepare('SELECT * FROM users WHERE username = ?').get(username);
        if (!user || user.is_active !== 1 || !verifyPassword(password, user.password_hash)) {
          return sendJson(res, 401, { error: 'Nama pengguna atau kata sandi salah' });
        }
        const assignedCartIds = user.role === 'vendor' ? getActiveAssignedCartIds(db, user.id) : [];
        const token = signToken({ userId: user.id, role: user.role });
        writeAudit(db, user.id, 'users', user.id, 'login', null, { username: user.username }, 'online');
        return sendJson(res, 200, {
          token,
          user: {
            id: user.id,
            name: user.name,
            username: user.username,
            role: user.role,
            isActive: true,
            assignedCartIds,
          },
        });
      }

      const user = authenticate(req);
      if (!user) {
        return sendJson(res, 401, { error: 'Autentikasi diperlukan atau sesi telah berakhir' });
      }

      if (req.method === 'GET' && pathname === '/api/auth/me') {
        return sendJson(res, 200, { user });
      }

      // CARTS
      if (req.method === 'GET' && pathname === '/api/carts') {
        if (user.role === 'admin') {
          const rows = db.prepare('SELECT * FROM carts ORDER BY cart_code ASC').all();
          return sendJson(res, 200, { data: rows });
        }
        if (user.assignedCartIds.length === 0) {
          return sendJson(res, 200, { data: [] });
        }
        const placeholders = user.assignedCartIds.map(() => '?').join(',');
        const rows = db
          .prepare(`SELECT * FROM carts WHERE id IN (${placeholders}) ORDER BY cart_code ASC`)
          .all(...user.assignedCartIds);
        return sendJson(res, 200, { data: rows });
      }

      if (pathname.startsWith('/api/carts')) {
        if (user.role !== 'admin') {
          return sendJson(res, 403, { error: 'Akses ditolak: hanya admin yang dapat mengelola gerobak' });
        }
        if (req.method === 'POST' && pathname === '/api/carts') {
          const body = await readJsonBody(req);
          const cartCode = typeof body.cart_code === 'string' ? body.cart_code.trim() : '';
          const cartName = typeof body.cart_name === 'string' ? body.cart_name.trim() : '';
          if (!cartCode || !cartName) {
            return sendJson(res, 400, { error: 'cart_code dan cart_name wajib diisi' });
          }
          const id = body.id && UUID_RE.test(body.id) ? body.id : crypto.randomUUID();
          const now = nowJakartaIso();
          db.prepare(
            'INSERT INTO carts (id, cart_code, cart_name, description, is_active, created_at, updated_at) VALUES (?, ?, ?, ?, 1, ?, ?)'
          ).run(id, cartCode, cartName, String(body.description || '').trim(), now, now);
          const created = db.prepare('SELECT * FROM carts WHERE id = ?').get(id);
          writeAudit(db, user.id, 'carts', id, 'create', null, created);
          return sendJson(res, 201, { data: created });
        }
        const match = pathname.match(/^\/api\/carts\/([^/]+)$/);
        if (match && req.method === 'PUT') {
          const existing = db.prepare('SELECT * FROM carts WHERE id = ?').get(match[1]);
          if (!existing) return sendJson(res, 404, { error: 'Gerobak tidak ditemukan' });
          const body = await readJsonBody(req);
          const now = nowJakartaIso();
          db.prepare(
            'UPDATE carts SET cart_code = ?, cart_name = ?, description = ?, is_active = ?, updated_at = ? WHERE id = ?'
          ).run(
            typeof body.cart_code === 'string' ? body.cart_code.trim() : existing.cart_code,
            typeof body.cart_name === 'string' ? body.cart_name.trim() : existing.cart_name,
            typeof body.description === 'string' ? body.description.trim() : existing.description,
            typeof body.is_active === 'number' ? body.is_active : existing.is_active,
            now,
            existing.id
          );
          const updated = db.prepare('SELECT * FROM carts WHERE id = ?').get(existing.id);
          writeAudit(db, user.id, 'carts', existing.id, 'update', existing, updated);
          return sendJson(res, 200, { data: updated });
        }
      }

      // USERS & ASSIGNMENTS (Admin only)
      if (pathname.startsWith('/api/users')) {
        if (user.role !== 'admin') {
          return sendJson(res, 403, { error: 'Akses ditolak: hanya admin yang dapat mengelola akun' });
        }
        if (req.method === 'GET' && pathname === '/api/users') {
          const rows = db
            .prepare('SELECT id, name, username, role, is_active, created_at, updated_at FROM users ORDER BY created_at ASC')
            .all();
          return sendJson(res, 200, { data: rows });
        }
        if (req.method === 'POST' && pathname === '/api/users') {
          const body = await readJsonBody(req);
          const name = typeof body.name === 'string' ? body.name.trim() : '';
          const username = typeof body.username === 'string' ? body.username.trim() : '';
          const password = typeof body.password === 'string' ? body.password : '';
          const role = body.role === 'admin' ? 'admin' : 'vendor';
          if (!name || !username || password.length < 4) {
            return sendJson(res, 400, { error: 'name, username, dan password (minimal 4 karakter) wajib diisi' });
          }
          const id = crypto.randomUUID();
          const now = nowJakartaIso();
          db.prepare(
            'INSERT INTO users (id, name, username, password_hash, role, is_active, created_at, updated_at) VALUES (?, ?, ?, ?, ?, 1, ?, ?)'
          ).run(id, name, username, hashPassword(password), role, now, now);
          const created = db
            .prepare('SELECT id, name, username, role, is_active, created_at, updated_at FROM users WHERE id = ?')
            .get(id);
          writeAudit(db, user.id, 'users', id, 'create', null, created);
          return sendJson(res, 201, { data: created });
        }
        const match = pathname.match(/^\/api\/users\/([^/]+)$/);
        if (match && req.method === 'PUT') {
          const existing = db.prepare('SELECT * FROM users WHERE id = ?').get(match[1]);
          if (!existing) return sendJson(res, 404, { error: 'Pengguna tidak ditemukan' });
          const body = await readJsonBody(req);
          if (existing.id === user.id && body.is_active === 0) {
            return sendJson(res, 400, { error: 'Admin tidak dapat menonaktifkan akunnya sendiri' });
          }
          const now = nowJakartaIso();
          const newName = typeof body.name === 'string' && body.name.trim() ? body.name.trim() : existing.name;
          const newActive = typeof body.is_active === 'number' ? body.is_active : existing.is_active;
          const newHash = typeof body.password === 'string' && body.password.length >= 4
            ? hashPassword(body.password)
            : existing.password_hash;
          db.prepare(
            'UPDATE users SET name = ?, is_active = ?, password_hash = ?, updated_at = ? WHERE id = ?'
          ).run(newName, newActive, newHash, now, existing.id);
          const updated = db
            .prepare('SELECT id, name, username, role, is_active, created_at, updated_at FROM users WHERE id = ?')
            .get(existing.id);
          const beforeSafe = { ...existing };
          delete beforeSafe.password_hash;
          writeAudit(db, user.id, 'users', existing.id, 'update', beforeSafe, updated);
          return sendJson(res, 200, { data: updated });
        }
      }

      if (pathname.startsWith('/api/assignments')) {
        if (user.role !== 'admin') {
          return sendJson(res, 403, { error: 'Akses ditolak: hanya admin yang dapat mengelola penugasan' });
        }
        if (req.method === 'GET' && pathname === '/api/assignments') {
          const rows = db.prepare('SELECT * FROM vendor_cart_assignments ORDER BY created_at DESC').all();
          return sendJson(res, 200, { data: rows });
        }
        if (req.method === 'POST' && pathname === '/api/assignments') {
          const body = await readJsonBody(req);
          if (!body.user_id || !body.cart_id) {
            return sendJson(res, 400, { error: 'user_id dan cart_id wajib diisi' });
          }
          const id = crypto.randomUUID();
          const now = nowJakartaIso();
          db.prepare(
            'INSERT INTO vendor_cart_assignments (id, user_id, cart_id, valid_from, valid_until, is_active, created_at) VALUES (?, ?, ?, ?, NULL, 1, ?)'
          ).run(id, body.user_id, body.cart_id, body.valid_from || now.slice(0, 10), now);
          const created = db.prepare('SELECT * FROM vendor_cart_assignments WHERE id = ?').get(id);
          writeAudit(db, user.id, 'vendor_cart_assignments', id, 'create', null, created);
          return sendJson(res, 201, { data: created });
        }
        const match = pathname.match(/^\/api\/assignments\/([^/]+)\/deactivate$/);
        if (match && req.method === 'PUT') {
          const existing = db.prepare('SELECT * FROM vendor_cart_assignments WHERE id = ?').get(match[1]);
          if (!existing) return sendJson(res, 404, { error: 'Penugasan tidak ditemukan' });
          const now = nowJakartaIso();
          db.prepare('UPDATE vendor_cart_assignments SET is_active = 0, valid_until = ? WHERE id = ?').run(
            now.slice(0, 10),
            existing.id
          );
          const updated = db.prepare('SELECT * FROM vendor_cart_assignments WHERE id = ?').get(existing.id);
          writeAudit(db, user.id, 'vendor_cart_assignments', existing.id, 'update', existing, updated);
          return sendJson(res, 200, { data: updated });
        }
      }

      // DAILY RECORDS
      if (pathname === '/api/records' && req.method === 'GET') {
        const cartId = url.searchParams.get('cartId');
        const date = url.searchParams.get('date');
        if (user.role === 'vendor') {
          if (cartId && !user.assignedCartIds.includes(cartId)) {
            return sendJson(res, 403, { error: 'Akses ditolak: penjual hanya dapat melihat gerobak miliknya sendiri' });
          }
          if (user.assignedCartIds.length === 0) {
            return sendJson(res, 200, { data: [] });
          }
          const targetCarts = cartId ? [cartId] : user.assignedCartIds;
          const placeholders = targetCarts.map(() => '?').join(',');
          const rows = date
            ? db
                .prepare(`SELECT * FROM daily_records WHERE cart_id IN (${placeholders}) AND business_date = ? AND is_void = 0 ORDER BY business_date DESC, session DESC`)
                .all(...targetCarts, date)
            : db
                .prepare(`SELECT * FROM daily_records WHERE cart_id IN (${placeholders}) AND is_void = 0 ORDER BY business_date DESC, session DESC`)
                .all(...targetCarts);
          return sendJson(res, 200, { data: rows.map(decorateRecord) });
        }

        // Admin
        let sql = 'SELECT * FROM daily_records WHERE is_void = 0';
        const params = [];
        if (cartId) {
          sql += ' AND cart_id = ?';
          params.push(cartId);
        }
        if (date) {
          sql += ' AND business_date = ?';
          params.push(date);
        }
        sql += ' ORDER BY business_date DESC, session DESC';
        const rows = db.prepare(sql).all(...params);
        return sendJson(res, 200, { data: rows.map(decorateRecord) });
      }

      if (pathname.startsWith('/api/records')) {
        if (user.role !== 'admin') {
          return sendJson(res, 403, { error: 'Akses ditolak: penjual tidak boleh membuat, mengubah, atau membatalkan catatan keuangan' });
        }
        if (req.method === 'POST' && pathname === '/api/records') {
          const body = await readJsonBody(req);
          const result = applyDailyRecordMutation(
            user,
            {
              id: body.operationId || crypto.randomUUID(),
              operationType: 'create',
              payload: { ...body, id: body.id || crypto.randomUUID() },
            },
            'online'
          );
          if (result.status === 'rejected') return sendJson(res, 400, { error: result.reason });
          if (result.status === 'conflict') return sendJson(res, 409, { error: result.reason, serverRecord: result.serverRecord });
          return sendJson(res, 201, { data: result.serverRecord });
        }
        const voidMatch = pathname.match(/^\/api\/records\/([^/]+)\/void$/);
        if (voidMatch && req.method === 'POST') {
          const body = await readJsonBody(req);
          const result = applyDailyRecordMutation(
            user,
            {
              id: body.operationId || crypto.randomUUID(),
              operationType: 'void',
              baseVersion: body.record_version,
              payload: { id: voidMatch[1] },
            },
            'online'
          );
          if (result.status === 'rejected') return sendJson(res, 400, { error: result.reason });
          if (result.status === 'conflict') return sendJson(res, 409, { error: result.reason, serverRecord: result.serverRecord });
          return sendJson(res, 200, { data: result.serverRecord });
        }
        const updateMatch = pathname.match(/^\/api\/records\/([^/]+)$/);
        if (updateMatch && req.method === 'PUT') {
          const body = await readJsonBody(req);
          const result = applyDailyRecordMutation(
            user,
            {
              id: body.operationId || crypto.randomUUID(),
              operationType: 'update',
              baseVersion: body.record_version,
              payload: { ...body, id: updateMatch[1] },
            },
            'online'
          );
          if (result.status === 'rejected') return sendJson(res, 400, { error: result.reason });
          if (result.status === 'conflict') return sendJson(res, 409, { error: result.reason, serverRecord: result.serverRecord });
          return sendJson(res, 200, { data: result.serverRecord });
        }
      }

      // SYNC
      if (req.method === 'GET' && pathname === '/api/sync/pull') {
        const serverTime = nowJakartaIso();
        if (user.role === 'vendor') {
          if (user.assignedCartIds.length === 0) {
            return sendJson(res, 200, { serverTime, carts: [], dailyRecords: [] });
          }
          const placeholders = user.assignedCartIds.map(() => '?').join(',');
          const carts = db.prepare(`SELECT * FROM carts WHERE id IN (${placeholders})`).all(...user.assignedCartIds);
          const dailyRecords = db
            .prepare(`SELECT * FROM daily_records WHERE cart_id IN (${placeholders}) AND is_void = 0 ORDER BY business_date DESC, session DESC`)
            .all(...user.assignedCartIds)
            .map(decorateRecord);
          return sendJson(res, 200, { serverTime, carts, dailyRecords });
        }
        const carts = db.prepare('SELECT * FROM carts ORDER BY cart_code ASC').all();
        const dailyRecords = db
          .prepare('SELECT * FROM daily_records WHERE is_void = 0 ORDER BY business_date DESC, session DESC')
          .all()
          .map(decorateRecord);
        return sendJson(res, 200, { serverTime, carts, dailyRecords });
      }

      if (req.method === 'POST' && pathname === '/api/sync/push') {
        if (user.role !== 'admin') {
          return sendJson(res, 403, { error: 'Akses ditolak: hanya admin yang boleh menyinkronkan mutasi' });
        }
        const body = await readJsonBody(req);
        const ops = Array.isArray(body.operations) ? body.operations : [];
        const results = [];
        db.exec('BEGIN IMMEDIATE;');
        try {
          for (const op of ops) {
            results.push(applyDailyRecordMutation(user, op, 'offline_sync'));
          }
          db.exec('COMMIT;');
        } catch (err) {
          db.exec('ROLLBACK;');
          throw err;
        }
        return sendJson(res, 200, { serverTime: nowJakartaIso(), results });
      }

      // AUDIT LOGS (Admin only)
      if (req.method === 'GET' && pathname === '/api/audit-logs') {
        if (user.role !== 'admin') {
          return sendJson(res, 403, { error: 'Akses ditolak: hanya admin yang dapat melihat audit log' });
        }
        const rows = db.prepare('SELECT * FROM audit_logs ORDER BY created_at DESC LIMIT 100').all();
        return sendJson(res, 200, { data: rows });
      }

      return sendJson(res, 404, { error: 'Endpoint tidak ditemukan' });
    } catch (err) {
      return sendJson(res, 500, { error: err.message || 'Kesalahan server internal' });
    }
  });
}

if (require.main === module) {
  const port = Number(process.env.PORT || 8080);
  const dbPath = process.env.DB_PATH || path.join(__dirname, '..', 'data', 'pentol_central.db');
  const db = initDatabase(dbPath);
  if (process.env.SEED_DEMO === '1') {
    seedDemoData(db);
  }
  const server = createAppServer(db);
  server.listen(port, '0.0.0.0', () => {
    console.log(`Pentol Asik Digital API berjalan di http://localhost:${port}`);
    console.log(`SQLite pusat: ${dbPath}`);
  });
}

module.exports = { createAppServer };
