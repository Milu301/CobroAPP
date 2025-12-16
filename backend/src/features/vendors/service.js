const { query } = require("../../db/pool");
const { AppError } = require("../../utils/appError");

async function listVendors(adminId, { q, status, limit, offset }) {
  const where = ["admin_id = $1", "deleted_at IS NULL"];
  const params = [adminId];
  let idx = 1;

  if (status) {
    params.push(status);
    where.push(`status = $${++idx}`);
  }

  if (q && q.trim() !== "") {
    params.push(`%${q.trim()}%`);
    where.push(`(name ILIKE $${++idx} OR email ILIKE $${idx} OR phone ILIKE $${idx})`);
  }

  params.push(limit);
  params.push(offset);

  const itemsRes = await query(
    `SELECT id, admin_id, email, name, phone, status, permissions, created_at, updated_at
     FROM vendors
     WHERE ${where.join(" AND ")}
     ORDER BY created_at DESC
     LIMIT $${idx + 1} OFFSET $${idx + 2}`,
    params
  );

  const totalRes = await query(
    `SELECT COUNT(*)::int AS total
     FROM vendors
     WHERE ${where.join(" AND ")}`,
    params.slice(0, idx)
  );

  return { items: itemsRes.rows, total: totalRes.rows[0]?.total || 0 };
}

async function getVendorById(vendorId) {
  const r = await query(
    `SELECT id, admin_id, email, name, phone, status, permissions, deleted_at, created_at, updated_at
     FROM vendors
     WHERE id = $1`,
    [vendorId]
  );
  return r.rows[0] || null;
}

async function createVendor({ adminId, email, passwordHash, name, phone, status, permissions }) {
  const r = await query(
    `INSERT INTO vendors (admin_id, email, password_hash, name, phone, status, permissions)
     VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb)
     RETURNING id, admin_id, email, name, phone, status, permissions, created_at, updated_at`,
    [adminId, email, passwordHash, name, phone || null, status, JSON.stringify(permissions || {})]
  );
  return r.rows[0];
}

async function updateVendor(vendorId, adminId, patch) {
  const allowed = ["email", "password_hash", "name", "phone", "status", "permissions"];
  const sets = [];
  const params = [];
  let i = 0;

  for (const key of allowed) {
    if (patch[key] === undefined) continue;
    params.push(key === "permissions" ? JSON.stringify(patch[key]) : patch[key]);
    sets.push(`${key} = $${++i}${key === "permissions" ? "::jsonb" : ""}`);
  }

  if (sets.length === 0) throw new AppError(400, "VALIDATION_ERROR", "Nada para actualizar");

  params.push(vendorId);
  params.push(adminId);

  const r = await query(
    `UPDATE vendors
     SET ${sets.join(", ")}
     WHERE id = $${++i} AND admin_id = $${++i} AND deleted_at IS NULL
     RETURNING id, admin_id, email, name, phone, status, permissions, created_at, updated_at`,
    params
  );

  return r.rows[0] || null;
}

async function softDeleteVendor(vendorId, adminId) {
  const r = await query(
    `UPDATE vendors
     SET deleted_at = now(), status = 'inactive'
     WHERE id = $1 AND admin_id = $2 AND deleted_at IS NULL
     RETURNING id`,
    [vendorId, adminId]
  );
  return r.rows[0] || null;
}

module.exports = { listVendors, getVendorById, createVendor, updateVendor, softDeleteVendor };
