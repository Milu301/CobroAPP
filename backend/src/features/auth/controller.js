const bcrypt = require("bcrypt");
const jwt = require("jsonwebtoken");
const { env } = require("../../config/env");
const { query } = require("../../db/pool");
const { created, fail } = require("../../utils/response");
const { auditLog } = require("../../services/audit.service");

async function adminLogin(req, res) {
  const { email, password } = req.body;

  const r = await query(
    `SELECT id, email, password_hash, status, subscription_expires_at
     FROM admins
     WHERE email = $1`,
    [email]
  );
  const admin = r.rows[0];
  if (!admin) return fail(res, 401, "UNAUTHORIZED", "Credenciales inválidas");
  if (admin.status !== "active") return fail(res, 403, "FORBIDDEN", "Cuenta deshabilitada");

  const now = new Date();
  if (now > new Date(admin.subscription_expires_at)) {
    await auditLog({
      adminId: admin.id,
      actorRole: "admin",
      actorId: admin.id,
      action: "ADMIN_LOGIN_EXPIRED",
      entityType: "admin",
      entityId: admin.id,
      requestIp: req.ctx.ip,
      userAgent: req.ctx.userAgent,
      requestId: req.ctx.requestId,
      meta: { email }
    });
    return fail(res, 403, "SUBSCRIPTION_EXPIRED", "La suscripción ha expirado");
  }

  const okPwd = await bcrypt.compare(password, admin.password_hash);
  if (!okPwd) return fail(res, 401, "UNAUTHORIZED", "Credenciales inválidas");

  await query(`UPDATE admins SET last_login_at = now() WHERE id = $1`, [admin.id]);

  const token = jwt.sign({ role: "admin" }, env.JWT_SECRET, { subject: admin.id, expiresIn: env.JWT_EXPIRES_IN });

  await auditLog({
    adminId: admin.id,
    actorRole: "admin",
    actorId: admin.id,
    action: "ADMIN_LOGIN",
    entityType: "admin",
    entityId: admin.id,
    requestIp: req.ctx.ip,
    userAgent: req.ctx.userAgent,
    requestId: req.ctx.requestId,
    meta: {}
  });

  return created(res, { token, admin: { id: admin.id, email: admin.email, subscription_expires_at: admin.subscription_expires_at } });
}

async function vendorLogin(req, res) {
  const { email, password } = req.body;

  const r = await query(
    `SELECT v.id, v.admin_id, v.email, v.password_hash, v.status, v.deleted_at, v.permissions,
            a.subscription_expires_at, a.status AS admin_status
     FROM vendors v
     JOIN admins a ON a.id = v.admin_id
     WHERE v.email = $1
       AND v.deleted_at IS NULL`,
    [email]
  );

  const vendor = r.rows[0];
  if (!vendor) return fail(res, 401, "UNAUTHORIZED", "Credenciales inválidas");

  if (vendor.admin_status !== "active") return fail(res, 403, "FORBIDDEN", "Admin deshabilitado");
  if (vendor.status !== "active") return fail(res, 403, "FORBIDDEN", "Vendor inactivo");

  const now = new Date();
  if (now > new Date(vendor.subscription_expires_at)) {
    await auditLog({
      adminId: vendor.admin_id,
      vendorId: vendor.id,
      actorRole: "vendor",
      actorId: vendor.id,
      action: "VENDOR_LOGIN_EXPIRED",
      entityType: "vendor",
      entityId: vendor.id,
      requestIp: req.ctx.ip,
      userAgent: req.ctx.userAgent,
      requestId: req.ctx.requestId,
      meta: { email }
    });
    return fail(res, 403, "SUBSCRIPTION_EXPIRED", "La suscripción ha expirado");
  }

  const okPwd = await bcrypt.compare(password, vendor.password_hash);
  if (!okPwd) return fail(res, 401, "UNAUTHORIZED", "Credenciales inválidas");

  await query(`UPDATE vendors SET last_login_at = now() WHERE id = $1`, [vendor.id]);

  const token = jwt.sign({ role: "vendor", adminId: vendor.admin_id }, env.JWT_SECRET, {
    subject: vendor.id,
    expiresIn: env.JWT_EXPIRES_IN
  });

  await auditLog({
    adminId: vendor.admin_id,
    vendorId: vendor.id,
    actorRole: "vendor",
    actorId: vendor.id,
    action: "VENDOR_LOGIN",
    entityType: "vendor",
    entityId: vendor.id,
    requestIp: req.ctx.ip,
    userAgent: req.ctx.userAgent,
    requestId: req.ctx.requestId,
    meta: {}
  });

  return created(res, { token, vendor: { id: vendor.id, admin_id: vendor.admin_id, email: vendor.email, permissions: vendor.permissions } });
}

module.exports = { adminLogin, vendorLogin };
