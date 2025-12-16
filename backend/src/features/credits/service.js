const { pool, query } = require("../../db/pool");
const { AppError } = require("../../utils/appError");

function round2(n) {
  return Math.round((Number(n) + Number.EPSILON) * 100) / 100;
}

function addDays(dateStr, days) {
  const d = new Date(dateStr + "T00:00:00.000Z");
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10); // YYYY-MM-DD
}

async function getClientById(clientId) {
  const r = await query(
    `SELECT id, admin_id, vendor_id, deleted_at
     FROM clients
     WHERE id = $1`,
    [clientId]
  );
  return r.rows[0] || null;
}

async function getVendorById(vendorId) {
  const r = await query(
    `SELECT id, admin_id, status, deleted_at, permissions
     FROM vendors
     WHERE id = $1`,
    [vendorId]
  );
  return r.rows[0] || null;
}

function permTrue(permissions, key) {
  if (!permissions) return false;
  if (typeof permissions === "object") return permissions[key] === true;
  return false;
}

async function createCredit(auth, clientId, payload) {
  const clientRow = await getClientById(clientId);
  if (!clientRow || clientRow.deleted_at) throw new AppError(404, "NOT_FOUND", "Cliente no encontrado");
  if (clientRow.admin_id !== auth.adminId) throw new AppError(403, "FORBIDDEN", "Cliente no pertenece a tu admin");

  // Resolver vendor_id
  let vendorId = null;

  if (auth.role === "vendor") {
    const v = await getVendorById(auth.vendorId);
    if (!v || v.deleted_at) throw new AppError(404, "NOT_FOUND", "Vendor no encontrado");
    if (v.admin_id !== auth.adminId) throw new AppError(403, "FORBIDDEN", "Vendor no pertenece a tu admin");
    if (String(v.status || "").toLowerCase() !== "active") throw new AppError(403, "FORBIDDEN", "Vendor inactivo");
    if (!permTrue(v.permissions, "canCreateCredits")) {
      throw new AppError(403, "FORBIDDEN", "No tienes permiso para crear créditos");
    }
    vendorId = auth.vendorId;
  } else {
    if (payload.vendor_id) {
      const v = await getVendorById(payload.vendor_id);
      if (!v || v.deleted_at) throw new AppError(404, "NOT_FOUND", "Vendor no encontrado");
      if (v.admin_id !== auth.adminId) throw new AppError(403, "FORBIDDEN", "Vendor no pertenece a tu admin");
      vendorId = v.id;
    } else {
      vendorId = clientRow.vendor_id || null;
    }
  }

  const principal = round2(payload.principal_amount);
  const interestRate = round2(payload.interest_rate || 0);
  const count = payload.installments_count;

  const total = round2(principal * (1 + interestRate / 100));
  const balance = total;

  // distribuir cuotas exactas en centavos
  const centsTotal = Math.round(total * 100);
  const baseCents = Math.floor(centsTotal / count);
  const remainder = centsTotal - baseCents * count;

  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    const cr = await client.query(
      `INSERT INTO credits
        (admin_id, client_id, vendor_id,
         principal_amount, interest_rate, installments_count, start_date,
         status, total_amount, balance, balance_amount, notes)
       VALUES
        ($1,$2,$3,$4,$5,$6,$7,'active',$8,$9,$10,$11)
       RETURNING
        id, admin_id, client_id, vendor_id,
        principal_amount::float8 AS principal_amount,
        interest_rate::float8 AS interest_rate,
        installments_count,
        start_date,
        status,
        total_amount::float8 AS total_amount,
        balance::float8 AS balance,
        balance_amount::float8 AS balance_amount,
        notes,
        created_at, updated_at`,
      [
        auth.adminId,
        clientId,
        vendorId,
        principal,
        interestRate,
        count,
        payload.start_date,
        total,
        balance,
        balance, // balance_amount = balance
        payload.notes || null
      ]
    );

    const credit = cr.rows[0];

    // insertar cuotas (por defecto diario: +1 día)
    for (let i = 1; i <= count; i++) {
      let cents = baseCents;
      if (i === count) cents = baseCents + remainder;
      const amountDue = cents / 100;

      const dueDate = addDays(payload.start_date, i - 1);

      await client.query(
        `INSERT INTO installments
          (credit_id, installment_number, due_date, amount_due, amount_paid, status)
         VALUES
          ($1,$2,$3,$4,0,'pending')`,
        [credit.id, i, dueDate, amountDue]
      );
    }

    await client.query("COMMIT");
    return credit;
  } catch (e) {
    await client.query("ROLLBACK");
    throw new AppError(500, "INTERNAL_ERROR", `Error creando crédito: ${e.message}`);
  } finally {
    client.release();
  }
}

async function getCreditForActor(auth, creditId) {
  const r = await query(
    `SELECT
       c.*,
       cl.vendor_id AS client_vendor_id
     FROM credits c
     JOIN clients cl ON cl.id = c.client_id
     WHERE c.id = $1
       AND c.deleted_at IS NULL
       AND cl.deleted_at IS NULL`,
    [creditId]
  );
  const row = r.rows[0];
  if (!row) throw new AppError(404, "NOT_FOUND", "Crédito no encontrado");

  if (row.admin_id !== auth.adminId) throw new AppError(403, "FORBIDDEN", "Crédito no pertenece a tu admin");

  // ✅ FIX: permitir al vendor operar créditos "unassigned" (sin vendor en crédito y sin vendor en cliente)
  // Esto alinea con smoke_tests.js donde:
  // - admin crea cliente (sin vendor_id)
  // - admin crea crédito (vendor_id queda null)
  // - vendor registra pago
  if (auth.role === "vendor") {
    const unassigned = (row.vendor_id == null && row.client_vendor_id == null);

    const ok =
      row.vendor_id === auth.vendorId ||
      row.client_vendor_id === auth.vendorId ||
      unassigned;

    if (!ok) throw new AppError(403, "FORBIDDEN", "No puedes acceder a este crédito");
  }

  return row;
}

async function createPayment(auth, creditId, payload) {
  const credit = await getCreditForActor(auth, creditId);

  if (auth.role === "vendor") {
    const v = await getVendorById(auth.vendorId);
    if (!v || v.deleted_at) throw new AppError(404, "NOT_FOUND", "Vendor no encontrado");
    if (v.admin_id !== auth.adminId) throw new AppError(403, "FORBIDDEN", "Vendor no pertenece a tu admin");
    if (String(v.status || "").toLowerCase() !== "active") throw new AppError(403, "FORBIDDEN", "Vendor inactivo");
  }

  const amount = round2(payload.amount);
  const paidAt = payload.paid_at ? new Date(payload.paid_at) : new Date();

  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    const payRes = await client.query(
      `INSERT INTO payments
        (credit_id, admin_id, vendor_id, amount, paid_at, method, note)
       VALUES
        ($1,$2,$3,$4,$5,$6,$7)
       RETURNING
        id, credit_id, admin_id, vendor_id,
        amount::float8 AS amount, paid_at, method, note, created_at`,
      [
        creditId,
        auth.adminId,
        auth.role === "vendor" ? auth.vendorId : null,
        amount,
        paidAt,
        payload.method || null,
        payload.note || null
      ]
    );
    const payment = payRes.rows[0];

    const instRes = await client.query(
      `SELECT id, installment_number, amount_due, amount_paid, due_date
       FROM installments
       WHERE credit_id = $1
         AND deleted_at IS NULL
         AND amount_paid < amount_due
       ORDER BY installment_number ASC
       FOR UPDATE`,
      [creditId]
    );

    let remainingCents = Math.round(amount * 100);
    const nowIso = new Date().toISOString();

    for (const inst of instRes.rows) {
      if (remainingCents <= 0) break;

      const dueCents = Math.round(Number(inst.amount_due) * 100);
      const paidCents = Math.round(Number(inst.amount_paid) * 100);
      const need = dueCents - paidCents;
      if (need <= 0) continue;

      const payCents = Math.min(need, remainingCents);
      const newPaidCents = paidCents + payCents;

      const fullyPaid = newPaidCents >= dueCents;

      const dueDate = new Date(inst.due_date + "T00:00:00.000Z");
      const today = new Date();
      const isPastDue = dueDate < new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate()));

      const status = fullyPaid ? "paid" : (isPastDue ? "late" : "pending");
      const paidAtVal = fullyPaid ? nowIso : null;

      await client.query(
        `UPDATE installments
         SET amount_paid = $1,
             status = $2,
             paid_at = COALESCE(paid_at, $3),
             updated_at = now()
         WHERE id = $4`,
        [newPaidCents / 100, status, paidAtVal, inst.id]
      );

      remainingCents -= payCents;
    }

    const balRes = await client.query(
      `SELECT
         COALESCE(SUM(GREATEST(amount_due - amount_paid, 0)),0) AS balance
       FROM installments
       WHERE credit_id = $1 AND deleted_at IS NULL`,
      [creditId]
    );
    const newBalance = round2(Number(balRes.rows[0].balance));
    const newStatus = newBalance <= 0 ? "paid" : "active";

    const upd = await client.query(
      `UPDATE credits
       SET balance = $1,
           balance_amount = $1,
           status = $2,
           updated_at = now()
       WHERE id = $3
       RETURNING
         id, admin_id, client_id, vendor_id,
         principal_amount::float8 AS principal_amount,
         interest_rate::float8 AS interest_rate,
         installments_count,
         start_date,
         status,
         total_amount::float8 AS total_amount,
         balance::float8 AS balance,
         balance_amount::float8 AS balance_amount,
         notes,
         created_at, updated_at`,
      [newBalance, newStatus, creditId]
    );

    await client.query("COMMIT");
    return { payment, credit: upd.rows[0] };
  } catch (e) {
    await client.query("ROLLBACK");
    throw new AppError(500, "INTERNAL_ERROR", `Error registrando pago: ${e.message}`);
  } finally {
    client.release();
  }
}

module.exports = { createCredit, createPayment };
