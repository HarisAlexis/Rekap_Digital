const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { initDatabase } = require('../src/db');
const { seedDemoData } = require('../src/seed_demo');
const { createAppServer } = require('../src/server');

async function startTestServer() {
  const db = initDatabase(':memory:');
  seedDemoData(db);
  const server = createAppServer(db);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  return { db, server, baseUrl: `http://127.0.0.1:${addr.port}` };
}

async function reqJson(baseUrl, path, { method = 'GET', token, body } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json();
  return { status: res.status, data };
}

test('Fase 2 Backend: Skema DATABASE.md, Rumus, Audit Log, RBAC & Sync Idempotency', async (t) => {
  const { db, server, baseUrl } = await startTestServer();
  t.after(() => server.close());

  // 1. Login Admin & Vendor1
  const adminLogin = await reqJson(baseUrl, '/api/auth/login', {
    method: 'POST',
    body: { username: 'admin', password: 'admin123' },
  });
  assert.equal(adminLogin.status, 200);
  assert.equal(adminLogin.data.user.role, 'admin');
  const adminToken = adminLogin.data.token;

  const vendorLogin = await reqJson(baseUrl, '/api/auth/login', {
    method: 'POST',
    body: { username: 'penjual1', password: 'penjual123' },
  });
  assert.equal(vendorLogin.status, 200);
  assert.equal(vendorLogin.data.user.role, 'vendor');
  assert.deepEqual(vendorLogin.data.user.assignedCartIds, ['33333333-3333-4333-8333-333333333331']);
  const vendorToken = vendorLogin.data.token;

  // 2. Vendor tidak boleh mutasi atau akses gerobak lain
  const vMutate = await reqJson(baseUrl, '/api/records', {
    method: 'POST',
    token: vendorToken,
    body: {
      cart_id: '33333333-3333-4333-8333-333333333331',
      business_date: '2026-12-14',
      session: 'session_2',
      sales_amount: 100000,
      expense_amount: 10000,
    },
  });
  assert.equal(vMutate.status, 403);

  const vOtherCart = await reqJson(
    baseUrl,
    '/api/records?cartId=33333333-3333-4333-8333-333333333332',
    { token: vendorToken }
  );
  assert.equal(vOtherCart.status, 403);

  const vAudit = await reqJson(baseUrl, '/api/audit-logs', { token: vendorToken });
  assert.equal(vAudit.status, 403);

  const vOwnRecords = await reqJson(baseUrl, '/api/records', { token: vendorToken });
  assert.equal(vOwnRecords.status, 200);
  assert.ok(vOwnRecords.data.data.every((r) => r.cart_id === '33333333-3333-4333-8333-333333333331'));

  // 3. Validasi integer Rupiah (float ditolak)
  const floatReject = await reqJson(baseUrl, '/api/records', {
    method: 'POST',
    token: adminToken,
    body: {
      cart_id: '33333333-3333-4333-8333-333333333331',
      business_date: '2026-12-14',
      session: 'session_2',
      sales_amount: 100000.5,
      expense_amount: 10000,
    },
  });
  assert.equal(floatReject.status, 400);

  // 4. Create daily_record dengan actual_deposit = null (belum_setor)
  const recId = crypto.randomUUID();
  const createNull = await reqJson(baseUrl, '/api/records', {
    method: 'POST',
    token: adminToken,
    body: {
      id: recId,
      cart_id: '33333333-3333-4333-8333-333333333331',
      business_date: '2026-12-14',
      session: 'session_2',
      sales_amount: 500000,
      expense_amount: 50000,
      actual_deposit: null,
    },
  });
  assert.equal(createNull.status, 201);
  assert.equal(createNull.data.data.expected_deposit, 450000);
  assert.equal(createNull.data.data.actual_deposit, null);
  assert.equal(createNull.data.data.difference_amount, null);
  assert.equal(createNull.data.data.deposit_status, 'belum_setor');
  assert.equal(createNull.data.data.reconciliation_status, 'belum_diperiksa');

  // 5. Duplikasi (cart_id, business_date, session) ditolak 409
  const dupSlot = await reqJson(baseUrl, '/api/records', {
    method: 'POST',
    token: adminToken,
    body: {
      cart_id: '33333333-3333-4333-8333-333333333331',
      business_date: '2026-12-14',
      session: 'session_2',
      sales_amount: 600000,
      expense_amount: 50000,
    },
  });
  assert.equal(dupSlot.status, 409);

  // 6. Update dengan actual_deposit = 455000 & deposited_at terlambat -> lebih & is_late = true
  const updateRec = await reqJson(baseUrl, `/api/records/${recId}`, {
    method: 'PUT',
    token: adminToken,
    body: {
      cart_id: '33333333-3333-4333-8333-333333333331',
      business_date: '2026-12-14',
      session: 'session_2',
      sales_amount: 500000,
      expense_amount: 50000,
      actual_deposit: 455000,
      deposited_at: '2026-12-14T20:15:00.000+07:00',
      record_version: 1,
    },
  });
  assert.equal(updateRec.status, 200);
  assert.equal(updateRec.data.data.difference_amount, 5000);
  assert.equal(updateRec.data.data.deposit_status, 'sudah_setor');
  assert.equal(updateRec.data.data.reconciliation_status, 'lebih');
  assert.equal(updateRec.data.data.is_late, true);
  assert.equal(updateRec.data.data.record_version, 2);

  // 7. Audit log mencatat before_json & after_json
  const auditRow = db
    .prepare("SELECT * FROM audit_logs WHERE entity_id = ? AND action = 'update'")
    .get(recId);
  assert.ok(auditRow.before_json);
  assert.ok(auditRow.after_json);

  // 8. Sync push idempotency & conflict detection
  const opId = crypto.randomUUID();
  const syncRecId = crypto.randomUUID();
  const payload = {
    id: syncRecId,
    cart_id: '33333333-3333-4333-8333-333333333332',
    business_date: '2026-12-14',
    session: 'session_2',
    sales_amount: 300000,
    expense_amount: 20000,
    actual_deposit: 280000,
  };
  const push1 = await reqJson(baseUrl, '/api/sync/push', {
    method: 'POST',
    token: adminToken,
    body: { operations: [{ id: opId, deviceId: 'android-1', operationType: 'create', payload }] },
  });
  assert.equal(push1.status, 200);
  assert.equal(push1.data.results[0].status, 'synced');

  const pushRetry = await reqJson(baseUrl, '/api/sync/push', {
    method: 'POST',
    token: adminToken,
    body: { operations: [{ id: opId, deviceId: 'android-1', operationType: 'create', payload }] },
  });
  assert.equal(pushRetry.status, 200);
  assert.equal(pushRetry.data.results[0].status, 'already_synced');

  // 9. Void (soft delete)
  const voidRes = await reqJson(baseUrl, `/api/records/${recId}/void`, {
    method: 'POST',
    token: adminToken,
    body: { record_version: 2 },
  });
  assert.equal(voidRes.status, 200);
  assert.equal(voidRes.data.data.is_void, 1);

  // 10. Fase 4: Manajemen Gerobak, Penjual & Penugasan
  const newCart = await reqJson(baseUrl, '/api/carts', {
    method: 'POST',
    token: adminToken,
    body: { cart_code: 'GRB-04', cart_name: 'Gerobak Kampus', description: 'Depan Kampus' },
  });
  assert.equal(newCart.status, 201);
  const newCartId = newCart.data.data.id;

  const newVendor = await reqJson(baseUrl, '/api/users', {
    method: 'POST',
    token: adminToken,
    body: { name: 'Rina', username: 'penjual3', password: 'password123', role: 'vendor' },
  });
  assert.equal(newVendor.status, 201);
  const newVendorId = newVendor.data.data.id;

  const assignRes = await reqJson(baseUrl, '/api/assignments', {
    method: 'POST',
    token: adminToken,
    body: { user_id: newVendorId, cart_id: newCartId },
  });
  assert.equal(assignRes.status, 201);

  const deactRes = await reqJson(baseUrl, `/api/assignments/${assignRes.data.data.id}/deactivate`, {
    method: 'PUT',
    token: adminToken,
  });
  assert.equal(deactRes.status, 200);
  assert.equal(deactRes.data.data.is_active, 0);
  assert.ok(deactRes.data.data.valid_until);
});

