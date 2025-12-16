const { query } = require("../db/pool");

async function auditLog({
  adminId,
  vendorId,
  actorRole,
  actorId,
  action,
  entityType,
  entityId,
  requestIp,
  userAgent,
  requestId,
  meta
}) {
  await query(
    `INSERT INTO audit_logs (
      admin_id, vendor_id, actor_role, actor_id, action, entity_type, entity_id,
      request_ip, user_agent, request_id, meta
    ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb)`,
    [
      adminId || null,
      vendorId || null,
      actorRole,
      actorId || null,
      action,
      entityType || null,
      entityId || null,
      requestIp || null,
      userAgent || null,
      requestId || null,
      JSON.stringify(meta || {})
    ]
  );
}

module.exports = { auditLog };
